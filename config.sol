// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// ==========================================================
// CONFIG КОНТРАКТ (хранение параметров DAO / Governance)
// ==========================================================

contract Config {

    // Адрес администратора (кто может менять настройки)
    address public owner;

    // Минимальное количество токенов для создания proposal
    uint256 public proposalThreshold;

    // Минимальный quorum (общее число голосов)
    uint256 public quorum;

    // Длительность голосования (в секундах)
    uint256 public votingDuration;

    // ================= EVENTS =================

    // Событие смены владельца
    event OwnershipTransferred(address indexed oldOwner, address indexed newOwner);

    // Событие обновления threshold
    event ProposalThresholdUpdated(uint256 oldValue, uint256 newValue);

    // Событие обновления quorum
    event QuorumUpdated(uint256 oldValue, uint256 newValue);

    // Событие обновления длительности голосования
    event VotingDurationUpdated(uint256 oldValue, uint256 newValue);

    // ================= MODIFIER =================

    // Модификатор: доступ только владельцу
    modifier onlyOwner() {
        require(msg.sender == owner, "NOT_OWNER");
        _;
    }

    // ================= CONSTRUCTOR =================

    constructor(
        uint256 _proposalThreshold,
        uint256 _quorum,
        uint256 _votingDuration
    ) {
        // Устанавливаем владельца
        owner = msg.sender;

        // Инициализируем параметры
        proposalThreshold = _proposalThreshold;
        quorum = _quorum;
        votingDuration = _votingDuration;
    }

    // ================= OWNERSHIP =================

    function transferOwnership(address newOwner) external onlyOwner {

        // Проверка: новый владелец не нулевой адрес
        require(newOwner != address(0), "ZERO_ADDRESS");

        // Сохраняем старого владельца
        address oldOwner = owner;

        // Передаем владение
        owner = newOwner;

        // Логируем событие
        emit OwnershipTransferred(oldOwner, newOwner);
    }

    // ================= UPDATE SETTINGS =================

    function setProposalThreshold(uint256 newValue) external onlyOwner {

        // Сохраняем старое значение
        uint256 oldValue = proposalThreshold;

        // Обновляем значение
        proposalThreshold = newValue;

        // Логируем событие
        emit ProposalThresholdUpdated(oldValue, newValue);
    }

    function setQuorum(uint256 newValue) external onlyOwner {

        // Сохраняем старое значение
        uint256 oldValue = quorum;

        // Обновляем quorum
        quorum = newValue;

        // Логируем событие
        emit QuorumUpdated(oldValue, newValue);
    }

    function setVotingDuration(uint256 newValue) external onlyOwner {

        // Проверка: длительность должна быть больше 0
        require(newValue > 0, "ZERO_DURATION");

        // Сохраняем старое значение
        uint256 oldValue = votingDuration;

        // Обновляем длительность
        votingDuration = newValue;

        // Логируем событие
        emit VotingDurationUpdated(oldValue, newValue);
    }
}