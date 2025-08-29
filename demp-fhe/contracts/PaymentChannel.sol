pragma solidity ^0.8.24;

import { FHE, euint32 } from "@fhevm/solidity/lib/FHE.sol";
import "./interfaces/IEncryptedToken.sol";

contract PaymentChannel {
    address public owner;
    IEncryptedToken public token;
    
    event EncryptedTransfer(address indexed to, bytes32 encryptedAmount);
    
    constructor(address _token) {
        owner = msg.sender;
        token = IEncryptedToken(_token);
    }
    
    // 执行加密转账
    function executeEncryptedTransfer(address to, euint32 encryptedAmount) external {
      
        
        // 调用代币合约的加密转账
        token.encryptedTransfer(to, encryptedAmount);
        
        // 发出事件
        emit EncryptedTransfer(to, FHE.toBytes32(encryptedAmount));
    }
}