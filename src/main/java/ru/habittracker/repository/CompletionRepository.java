package ru.habittracker.repository;

import java.time.LocalDate;
import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;
import ru.habittracker.model.Completion;

public interface CompletionRepository extends JpaRepository<Completion, Long> {

    boolean existsByHabitIdAndDate(Long habitId, LocalDate date);

    List<Completion> findByHabitIdOrderByDateAsc(Long habitId);
}
