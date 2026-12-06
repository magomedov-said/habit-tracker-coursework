package ru.habittracker.repository;

import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;
import ru.habittracker.model.Habit;

public interface HabitRepository extends JpaRepository<Habit, Long> {

    List<Habit> findAllByOrderByIdAsc();
}
