package ru.habittracker.service;

import java.time.LocalDate;
import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import ru.habittracker.model.Completion;
import ru.habittracker.model.Habit;
import ru.habittracker.repository.CompletionRepository;
import ru.habittracker.repository.HabitRepository;

@Service
@Transactional
public class HabitService {

    private final HabitRepository habitRepository;
    private final CompletionRepository completionRepository;

    public HabitService(HabitRepository habitRepository, CompletionRepository completionRepository) {
        this.habitRepository = habitRepository;
        this.completionRepository = completionRepository;
    }

    public Habit create(String name) {
        return habitRepository.save(new Habit(name.strip()));
    }

    @Transactional(readOnly = true)
    public List<Habit> findAll() {
        return habitRepository.findAllByOrderByIdAsc();
    }

    public Habit rename(Long id, String name) {
        Habit habit = findHabit(id);
        habit.setName(name.strip());
        return habitRepository.save(habit);
    }

    public boolean markCompleted(Long habitId, LocalDate date) {
        Habit habit = findHabit(habitId);
        if (completionRepository.existsByHabitIdAndDate(habitId, date)) {
            return false;
        }
        completionRepository.saveAndFlush(new Completion(habit, date));
        return true;
    }

    @Transactional(readOnly = true)
    public List<LocalDate> findHistory(Long habitId) {
        findHabit(habitId);
        return completionRepository.findByHabitIdOrderByDateAsc(habitId).stream()
                .map(Completion::getDate)
                .toList();
    }

    private Habit findHabit(Long id) {
        return habitRepository.findById(id).orElseThrow(() -> new HabitNotFoundException(id));
    }
}
