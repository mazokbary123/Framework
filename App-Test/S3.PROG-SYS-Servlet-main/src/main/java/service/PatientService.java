package service;

import java.util.Date;
import java.util.List;
import java.util.Optional;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import model.Patient;
import repository.PatientRepository;

@Service
public class PatientService {

    @Autowired
    private PatientRepository patientRepository;

    @Transactional(readOnly = true)
    public List<Patient> findAll() {
        return patientRepository.findAllByOrderByNomAsc();
    }

    @Transactional(readOnly = true)
    public List<Patient> search(String motCle) {
        if (motCle == null || motCle.trim().isEmpty()) {
            return findAll();
        }
        String m = motCle.trim();
        return patientRepository.findByNomContainingIgnoreCaseOrPrenomContainingIgnoreCaseOrderByNomAsc(m, m);
    }

    @Transactional(readOnly = true)
    public Optional<Patient> findById(Long id) {
        return patientRepository.findById(id);
    }

    @Transactional
    public Patient save(Patient patient) {
        validate(patient);
        return patientRepository.save(patient);
    }

    @Transactional
    public void deleteById(Long id) {
        if (!patientRepository.existsById(id)) {
            throw new IllegalArgumentException("Patient introuvable (id = " + id + ").");
        }
        patientRepository.deleteById(id);
    }

    @Transactional(readOnly = true)
    public long count() {
        return patientRepository.count();
    }

    private void validate(Patient p) {
        if (isBlank(p.getNom())) {
            throw new IllegalArgumentException("Le nom est obligatoire.");
        }
        if (isBlank(p.getPrenom())) {
            throw new IllegalArgumentException("Le prénom est obligatoire.");
        }
        if (p.getDateNaissance() == null) {
            throw new IllegalArgumentException("La date de naissance est obligatoire (format AAAA-MM-JJ).");
        }
        if (p.getDateNaissance().after(new Date())) {
            throw new IllegalArgumentException("La date de naissance ne peut pas être dans le futur.");
        }
        if (!"M".equals(p.getSexe()) && !"F".equals(p.getSexe())) {
            throw new IllegalArgumentException("Le sexe doit être 'M' ou 'F'.");
        }

        p.setNom(p.getNom().trim());
        p.setPrenom(p.getPrenom().trim());
        if (isBlank(p.getEmail())) {
            p.setEmail(null);
        } else {
            p.setEmail(p.getEmail().trim());
            Optional<Patient> existant = patientRepository.findByEmail(p.getEmail());
            if (existant.isPresent() && !existant.get().getId().equals(p.getId())) {
                throw new IllegalArgumentException("L'email " + p.getEmail() + " est déjà utilisé par un autre patient.");
            }
        }
        if (p.getId() != null && !patientRepository.existsById(p.getId())) {
            throw new IllegalArgumentException("Patient introuvable (id = " + p.getId() + ").");
        }
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}
