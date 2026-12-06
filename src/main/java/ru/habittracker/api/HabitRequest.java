package ru.habittracker.api;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record HabitRequest(
        @NotBlank(message = "Название привычки не должно быть пустым")
        @Size(max = 200, message = "Название привычки не должно превышать 200 символов")
        String name) {
}
