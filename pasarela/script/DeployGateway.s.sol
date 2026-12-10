// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

interface IPaymentReceiptAdmin is IReceiptNFT {
    function setMinter(address newMinter) external;
    function setReceiptURI(string calldata newURI) external;
}

contract DeployGateway is Script {
    uint16 internal constant FEE_BPS = 250;
    string internal constant RECEIPT_URI = "ipfs://CID_DEL_JSON";

    function run() external returns (PaymentGateway gateway) {
        address ownerAddr = vm.envAddress("OWNER_ADDRESS");
        address tokenAddr = vm.envAddress("TOKEN_ADDRESS");
        address receiptAddr = vm.envAddress("RECEIPT_ADDRESS");

        vm.startBroadcast();
        gateway = new PaymentGateway(
            IERC20(tokenAddr),
            IReceiptNFT(receiptAddr),
            ownerAddr,
            FEE_BPS
        );
        IPaymentReceiptAdmin(receiptAddr).setMinter(address(gateway));
        IPaymentReceiptAdmin(receiptAddr).setReceiptURI(RECEIPT_URI);
        vm.stopBroadcast();

        console2.log("PaymentGateway deployed at:", address(gateway));
    }
}
