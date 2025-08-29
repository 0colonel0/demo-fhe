pragma solidity ^0.8.24;

import { euint32 } from "@fhevm/solidity/lib/FHE.sol";

interface IEncryptedToken {
    function encryptedTransfer(address to, euint32 encryptedAmount) external;
    function balanceOf(address account) external view returns (euint32);
}