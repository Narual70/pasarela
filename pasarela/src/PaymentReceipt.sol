// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {ERC721URIStorage} from "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract PaymentReceipt is ERC721, ERC721URIStorage, Ownable {
    error NotMinter(address caller);

    event MinterUpdated(address indexed minter);
    event ReceiptIssued(uint256 indexed tokenId, address indexed to, string uri);

    uint256 private _nextTokenId;
    address public minter;
    string public receiptURI; // ipfs://CID_DEL_JSON del Lab 3

    constructor(address initialOwner, string memory initialReceiptURI)
        ERC721("PaymentReceipt", "RCPT")
        Ownable(initialOwner)
    {
        receiptURI = initialReceiptURI;
    }

    function setReceiptURI(string calldata uri) external onlyOwner {
        receiptURI = uri;
    }

    function setMinter(address newMinter) external onlyOwner {
        if (newMinter == address(0)) revert NotMinter(address(0));
        minter = newMinter;
        emit MinterUpdated(newMinter); 
    }

    function mintReceipt(address to) external returns (uint256 tokenId) {
        if (msg.sender != minter) revert NotMinter(msg.sender);
        tokenId = _nextTokenId++;
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, receiptURI);
        emit ReceiptIssued(tokenId, to, receiptURI);
    }

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721, ERC721URIStorage)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721URIStorage)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}