// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract PasarelaToken is ERC20, Ownable {
uint256 public constant INITIAL_SUPPLY = 1_000_000;

constructor(address initialOwner)
    ERC20("Pasarela Credit", "PASCR")
    Ownable(initialOwner)
{
    _mint(initialOwner, INITIAL_SUPPLY * 10 ** decimals());
}

function mint(address to, uint256 amount) public onlyOwner {
    _mint(to, amount);
}
}
