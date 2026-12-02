package repository;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

import model.Patient;

public interface PatientRepository extends JpaRepository<Patient, Long> {

    Optional<Patient> findByEmail(String email);

    List<Patient> findByNomContainingIgnoreCaseOrPrenomContainingIgnoreCaseOrderByNomAsc(String nom, String prenom);

    List<Patient> findAllByOrderByNomAsc();
}
