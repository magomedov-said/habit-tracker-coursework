package ru.habittracker.api;

import ru.habittracker.model.Habit;

public record HabitResponse(Long id, String name) {

    public static HabitResponse from(Habit habit) {
        return new HabitResponse(habit.getId(), habit.getName());
    }
}
