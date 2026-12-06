package ru.habittracker.model;

import java.time.LocalDate;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

@Entity
@Table(name = "completions", uniqueConstraints = {
        @UniqueConstraint(name = "uq_completion_habit_date", columnNames = {"habit_id", "completed_on"})
})
public class Completion {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "habit_id", nullable = false)
    private Habit habit;

    @Column(name = "completed_on", nullable = false)
    private LocalDate date;

    protected Completion() {
    }

    public Completion(Habit habit, LocalDate date) {
        this.habit = habit;
        this.date = date;
    }

    public LocalDate getDate() {
        return date;
    }
}
