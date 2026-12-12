package com.mova.privacy.api;

import com.mova.core.security.CurrentUser;
import com.mova.privacy.api.dto.AccountExport;
import com.mova.privacy.api.dto.DeleteAccountRequest;
import com.mova.privacy.app.PrivacyService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.time.ZoneId;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Data-subject rights on the account itself. Mounted under {@code /me} because both endpoints act
 * on the caller and nothing else: there is no id in the path a client could tamper with.
 */
@RestController
@RequestMapping("/api/v1/me")
@Tag(name = "Privacy", description = "Export and erasure of the caller's personal data")
public class PrivacyController {

    /** Same window the diary uses; the filename should show the user's date, not the server's. */
    private static final ZoneId ZONE = ZoneId.of("Africa/Luanda");

    private final PrivacyService privacyService;

    public PrivacyController(PrivacyService privacyService) {
        this.privacyService = privacyService;
    }

    @GetMapping("/export")
    @Operation(summary = "Download everything MOVA holds about the caller as a JSON file")
    public ResponseEntity<AccountExport> export() {
        AccountExport export = privacyService.export(CurrentUser.id());
        String filename = "mova-export-" + LocalDate.now(ZONE) + ".json";

        return ResponseEntity.ok()
                .contentType(MediaType.APPLICATION_JSON)
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        "attachment; filename=\"" + filename + "\"")
                .body(export);
    }

    @DeleteMapping
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Erase the account and every record attached to it (irreversible)")
    public void erase(@Valid @RequestBody DeleteAccountRequest request) {
        privacyService.erase(CurrentUser.id(), request.password());
    }
}
