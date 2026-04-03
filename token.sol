// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// ==========================================================
// ERC20 TOKEN ДЛЯ GOVERNANCE (голосование)
// ==========================================================

contract Token {

    // Название токена
    string public name = "Token";

    // Символ токена
    string public symbol = "L43";

    // Количество знаков после запятой (как у ETH = 18)
    uint8 public decimals = 18;

    // Общее количество токенов
    uint256 public totalSupply;

    // Балансы пользователей (адрес => количество токенов)
    mapping(address => uint256) public balanceOf;

    // Разрешения (allowances) для передачи от имени другого адреса
    // owner => spender => amount
    mapping(address => mapping(address => uint256)) public allowance;

    // ================= EVENTS =================

    // Событие перевода токенов
    event Transfer(address indexed from, address indexed to, uint256 value);

    // Событие подтверждения allowance
    event Approval(address indexed owner, address indexed spender, uint256 value);

    // ================= CONSTRUCTOR =================

    constructor(uint256 initialSupply) {
        // Минтим (создаем) начальное количество токенов отправителю
        _mint(msg.sender, initialSupply);
    }

    // ================= TRANSFER =================

    function transfer(address to, uint256 amount) external returns (bool) {

        // Вызываем внутреннюю функцию перевода
        _transfer(msg.sender, to, amount);

        return true;
    }

    // ================= APPROVE =================

    function approve(address spender, uint256 amount) external returns (bool) {

        // Устанавливаем разрешение
        allowance[msg.sender][spender] = amount;

        // Логируем событие
        emit Approval(msg.sender, spender, amount);

        return true;
    }

    // ================= TRANSFER FROM =================

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {

        // Получаем текущий allowance
        uint256 currentAllowance = allowance[from][msg.sender];

        // Проверка: достаточно ли разрешения
        require(currentAllowance >= amount, "INSUFFICIENT_ALLOWANCE");

        // Уменьшаем allowance
        allowance[from][msg.sender] = currentAllowance - amount;

        // Выполняем перевод
        _transfer(from, to, amount);

        return true;
    }

    // ================= INTERNAL TRANSFER =================

    function _transfer(address from, address to, uint256 amount) internal {

        // Проверка: нельзя отправлять на нулевой адрес
        require(to != address(0), "TRANSFER_TO_ZERO");

        // Проверка: достаточно ли токенов
        require(balanceOf[from] >= amount, "INSUFFICIENT_BALANCE");

        // Уменьшаем баланс отправителя
        balanceOf[from] -= amount;

        // Увеличиваем баланс получателя
        balanceOf[to] += amount;

        // Логируем событие
        emit Transfer(from, to, amount);
    }

    // ================= MINT =================

    function _mint(address to, uint256 amount) internal {

        // Проверка: нельзя минтить на нулевой адрес
        require(to != address(0), "MINT_TO_ZERO");

        // Увеличиваем общее предложение токенов
        totalSupply += amount;

        // Увеличиваем баланс получателя
        balanceOf[to] += amount;

        // Логируем событие (from = address(0) означает создание токенов)
        emit Transfer(address(0), to, amount);
    }
}