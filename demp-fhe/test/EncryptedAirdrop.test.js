const { expect } = require("chai");
const { ethers, fhevm } = require("hardhat");
const { FhevmType } = require("@fhevm/hardhat-plugin");

describe("EncryptedAirdrop", function () {
  let airdrop, paymentChannel;
  let owner, user1, user2;
  const now = Math.floor(Date.now() / 1000);
  const claimStartTime = now + 60; // 1分钟后开始
  const claimEndTime = now + 3600; // 1小时后结束

  before(async () => {
    [owner, user1, user2] = await ethers.getSigners();
    
    // 部署支付通道
    const PaymentChannel = await ethers.getContractFactory("PaymentChannel");
    paymentChannel = await PaymentChannel.deploy(ethers.ZeroAddress); 
    await paymentChannel.waitForDeployment();
    
    // 部署空投合约
    const Airdrop = await ethers.getContractFactory("EncryptedAirdrop");
    airdrop = await Airdrop.deploy(claimStartTime, claimEndTime);
    await airdrop.waitForDeployment();
    
    // 设置支付通道
    await airdrop.setPaymentChannel(paymentChannel.target);
  });

  it("should set airdrop for user", async function () {
    // 为用户1创建加密的空投金额（100代币）
    const encryptedAmount = await fhevm
      .createEncryptedInput(airdrop.target, owner.address)
      .add32(100)
      .encrypt();

    // 管理员设置空投
    await airdrop.connect(owner).setAirdrop(
      user1.address,
      encryptedAmount.handles[0],
      encryptedAmount.inputProof
    );

    // 检查用户是否已设置
    const userAmount = await airdrop.getEncryptedAirdrop(user1.address);
    
    // 用户自己解密
    const decryptedAmount = await fhevm.userDecryptEuint(
      FhevmType.euint32,
      userAmount,
      airdrop.target,
      user1
    );
    
    expect(decryptedAmount).to.equal(100);
  });

  it("should claim airdrop", async function () {
    // 等待空投开始
    await network.provider.send("evm_increaseTime", [61]);
    await network.provider.send("evm_mine");
    
    // 创建领取证明
    const claimProof = await fhevm
      .createEncryptedInput(airdrop.target, user1.address)
      .add32(100) // 实际应用中应包含更多验证数据
      .encrypt();

    // 领取空投
    await expect(airdrop.connect(user1).claimAirdrop(claimProof.inputProof))
      .to.emit(airdrop, "AirdropClaimed")
      .withArgs(user1.address, ethers.anyBytes);
      
    // 检查领取状态
    const claimedStatus = await airdrop.hasClaimed(user1.address);
    const isClaimed = await fhevm.userDecryptEbool(
      claimedStatus,
      airdrop.target,
      user1
    );
    expect(isClaimed).to.be.true;
  });

  it("should prevent double claim", async function () {
    const claimProof = await fhevm
      .createEncryptedInput(airdrop.target, user1.address)
      .add32(100)
      .encrypt();

    await expect(
      airdrop.connect(user1).claimAirdrop(claimProof.inputProof)
    ).to.be.revertedWithCustomError(airdrop, "AlreadyClaimed");
  });

  it("should prevent claim outside of timeframe", async function () {
    // 等待空投结束
    await network.provider.send("evm_increaseTime", [3600]);
    await network.provider.send("evm_mine");
    
    const claimProof = await fhevm
      .createEncryptedInput(airdrop.target, user2.address)
      .add32(100)
      .encrypt();

    await expect(
      airdrop.connect(user2).claimAirdrop(claimProof.inputProof)
    ).to.be.revertedWithCustomError(airdrop, "ClaimEnded");
  });
});
