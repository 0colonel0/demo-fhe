pragma solidity ^0.8.24;

import { FHE, euint32, ebool, inEuint32 } from "@fhevm/solidity/lib/FHE.sol";
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";
import "./interfaces/IEncryptedToken.sol";
import "./PaymentChannel.sol";

contract EncryptedAirdrop is SepoliaConfig {
    // 加密状态变量
    mapping(address => ebool) private _hasClaimed;
    mapping(address => euint32) private _encryptedAmounts;
    euint32 private _encryptedTotalSupply;
    
    // 公共参数
    address public owner;
    uint32 public constant MAX_SUPPLY = 1000000; // 最大供应量
    uint256 public claimStartTime;
    uint256 public claimEndTime;
    
    // 支付通道
    PaymentChannel public paymentChannel;
    
    // 事件
    event AirdropSet(address indexed user);
    event AirdropClaimed(address indexed user, bytes32 encryptedAmount);
    event FundsDeposited(uint256 amount);
    event PaymentChannelUpdated(address newChannel);

    // 错误
    error NotOwner();
    error ClaimNotStarted();
    error ClaimEnded();
    error AlreadyClaimed();
    error InsufficientSupply();
    error InvalidProof();

    constructor(uint256 _claimStartTime, uint256 _claimEndTime) {
        owner = msg.sender;
        claimStartTime = _claimStartTime;
        claimEndTime = _claimEndTime;
        
        // 初始化加密总量
        _encryptedTotalSupply = FHE.asEuint32(MAX_SUPPLY);
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }
    
    modifier claimActive() {
        if (block.timestamp < claimStartTime) revert ClaimNotStarted();
        if (block.timestamp > claimEndTime) revert ClaimEnded();
        _;
    }

    // 设置支付通道
    function setPaymentChannel(address _paymentChannel) external onlyOwner {
        paymentChannel = PaymentChannel(_paymentChannel);
        emit PaymentChannelUpdated(_paymentChannel);
    }

    // 存款函数（接收空投资金）
    receive() external payable {
        emit FundsDeposited(msg.value);
    }

    // === 管理员函数 ===
    
    // 设置加密空投金额
    function setAirdrop(
        address user,
        inEuint32 calldata encryptedAmount,
        bytes calldata inputProof
    ) external onlyOwner {
        // 验证证明
        if (!FHE.verify(inputProof)) revert InvalidProof();
        euint32 amount = FHE.fromExternal(encryptedAmount, inputProof);
        
        // 检查是否已设置
        if (!FHE.isInitialized(_encryptedAmounts[user])) {
            // 检查剩余供应量
            ebool isSufficient = FHE.gt(_encryptedTotalSupply, amount);
            if (!FHE.decrypt(isSufficient)) revert InsufficientSupply();
            
            // 更新总量
            _encryptedTotalSupply = FHE.cmux(isSufficient, FHE.sub(_encryptedTotalSupply, amount), _encryptedTotalSupply);
            
            // 设置用户金额
            _encryptedAmounts[user] = amount;
            
            // 授权用户解密自己的金额
            FHE.allow(amount, user);
            emit AirdropSet(user);
        }
    }

    // === 用户函数 ===
    
    // 领取空投（前端调用）
    function claimAirdrop(bytes calldata claimProof) external claimActive {
        // 检查是否已领取
        if (FHE.decrypt(_hasClaimed[msg.sender])) revert AlreadyClaimed();
        
        // 验证领取证明
        if (!_verifyClaimProof(msg.sender, claimProof)) revert InvalidProof();
        
        // 标记为已领取
        _hasClaimed[msg.sender] = FHE.asEbool(true);
        
        // 获取加密金额
        euint32 amount = _encryptedAmounts[msg.sender];
        
        // 通过支付通道执行转账
        paymentChannel.executeEncryptedTransfer(msg.sender, amount);
        
        // 发出事件（包含加密金额的哈希）
        emit AirdropClaimed(msg.sender, FHE.toBytes32(amount));
    }

    // === 视图函数 ===
    
    // 获取加密的空投金额
    function getEncryptedAirdrop(address user) external view returns (euint32) {
        return _encryptedAmounts[user];
    }
    
    // 检查是否已领取
    function hasClaimed(address user) external view returns (ebool) {
        return _hasClaimed[user];
    }
    
    // 获取加密的总供应量（仅管理员可解密）
    function getEncryptedTotalSupply() external view onlyOwner returns (euint32) {
        return _encryptedTotalSupply;
    }
    
    // 验证领取证明（简化版，实际应使用ZK证明）
    function _verifyClaimProof(address user, bytes memory proof) private pure returns (bool) {
        // 在实际应用中，这里应验证零知识证明
        // 简化版：检查证明长度是否大于0
        return proof.length > 0;
    }
}