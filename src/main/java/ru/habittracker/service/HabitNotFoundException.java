package ru.habittracker.service;

public class HabitNotFoundException extends RuntimeException {

    public HabitNotFoundException(Long id) {
        super("Привычка с идентификатором " + id + " не найдена");
    }
}
