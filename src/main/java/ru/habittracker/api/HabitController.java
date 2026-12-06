package ru.habittracker.api;

import java.net.URI;
import java.time.LocalDate;
import java.util.List;

import jakarta.validation.Valid;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import ru.habittracker.service.HabitService;

@RestController
@RequestMapping("/api/habits")
public class HabitController {

    private final HabitService habitService;

    public HabitController(HabitService habitService) {
        this.habitService = habitService;
    }

    @PostMapping
    public ResponseEntity<HabitResponse> create(@Valid @RequestBody HabitRequest request) {
        HabitResponse response = HabitResponse.from(habitService.create(request.name()));
        return ResponseEntity.created(URI.create("/api/habits/" + response.id())).body(response);
    }

    @GetMapping
    public List<HabitResponse> findAll() {
        return habitService.findAll().stream().map(HabitResponse::from).toList();
    }

    @PutMapping("/{id}")
    public HabitResponse rename(@PathVariable Long id, @Valid @RequestBody HabitRequest request) {
        return HabitResponse.from(habitService.rename(id, request.name()));
    }

    @PutMapping("/{id}/completions/{date}")
    public ResponseEntity<Void> markCompleted(
            @PathVariable Long id,
            @PathVariable @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        boolean created = habitService.markCompleted(id, date);
        return ResponseEntity.status(created ? HttpStatus.CREATED : HttpStatus.OK).build();
    }

    @GetMapping("/{id}/completions")
    public List<LocalDate> findHistory(@PathVariable Long id) {
        return habitService.findHistory(id);
    }
}
