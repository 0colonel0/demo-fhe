const { ethers } = require("hardhat");

async function main() {
  const [deployer] = await ethers.getSigners();
  
  console.log("Deploying contracts with the account:", deployer.address);
  
  // 获取当前时间戳
  const currentTime = Math.floor(Date.now() / 1000);
  const claimStartTime = currentTime + 600; // 10分钟后开始
  const claimEndTime = currentTime + 2592000; // 30天后结束
  
  // 部署支付通道
  const PaymentChannel = await ethers.getContractFactory("PaymentChannel");
  const paymentChannel = await PaymentChannel.deploy(ethers.ZeroAddress);
  await paymentChannel.waitForDeployment();
  console.log("PaymentChannel deployed to:", paymentChannel.target);
  
  // 部署空投合约
  const Airdrop = await ethers.getContractFactory("EncryptedAirdrop");
  const airdrop = await Airdrop.deploy(claimStartTime, claimEndTime);
  await airdrop.waitForDeployment();
  console.log("EncryptedAirdrop deployed to:", airdrop.target);
  
  // 设置支付通道
  await airdrop.setPaymentChannel(paymentChannel.target);
  console.log("Payment channel set to:", paymentChannel.target);
  
  // 存款
  await deployer.sendTransaction({
    to: airdrop.target,
    value: ethers.parseEther("1")
  });
  
  console.log("Contracts deployed and initialized successfully!");
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
