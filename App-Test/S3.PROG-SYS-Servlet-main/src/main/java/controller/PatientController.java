package controller;

import java.util.List;

import org.springframework.context.ApplicationContext;

import mg.itu.myframework.annotation.Controller;
import mg.itu.myframework.annotation.ObjectArg;
import mg.itu.myframework.annotation.UrlMapping;
import mg.itu.myframework.annotation.WebApi;
import mg.itu.myframework.model.ModelAndView;
import model.Patient;
import service.PatientService;

/**
 * CRUD Patient via le framework.
 *
 *   GET  /patients            liste (+ recherche ?q=)
 *   GET  /patient-form        formulaire d'ajout ; ?id=X pour modifier
 *   POST /patient-save        insertion / mise a jour (champs patient.xxx -> @ObjectArg)
 *   GET  /patient-fiche?id=X  detail
 *   POST /patient-delete      suppression (id)
 *   GET  /api/patients        liste en JSON (@WebApi)
 */
@Controller
public class PatientController {

    private PatientService service(ApplicationContext ctx) {
        if (ctx == null) {
            throw new IllegalStateException("Contexte Spring indisponible : verifiez ContextLoaderListener dans web.xml.");
        }
        return ctx.getBean(PatientService.class);
    }

    @UrlMapping(url = "/patients", method = "GET")
    public ModelAndView list(ApplicationContext ctx, String q) {
        return listView(ctx, q, null, null);
    }

    @UrlMapping(url = "/patient-form", method = "GET")
    public ModelAndView form(ApplicationContext ctx, String id) {
        Long patientId = parseId(id);
        if (patientId == null) {
            return formView(new Patient(), null);
        }
        Patient patient = service(ctx).findById(patientId).orElse(null);
        if (patient == null) {
            return listView(ctx, null, null, "Patient introuvable (id = " + patientId + ").");
        }
        return formView(patient, null);
    }

    @UrlMapping(url = "/patient-save", method = "POST")
    public ModelAndView save(ApplicationContext ctx, @ObjectArg Patient patient) {
        boolean creation = patient.getId() == null;
        try {
            Patient saved = service(ctx).save(patient);
            String msg = creation
                    ? "Patient " + saved.getNom() + " " + saved.getPrenom() + " ajouté (id = " + saved.getId() + ")."
                    : "Patient " + saved.getNom() + " " + saved.getPrenom() + " modifié.";
            return listView(ctx, null, msg, null);
        } catch (Exception e) {
            return formView(patient, rootMessage(e));
        }
    }

    @UrlMapping(url = "/patient-fiche", method = "GET")
    public ModelAndView fiche(ApplicationContext ctx, String id) {
        Long patientId = parseId(id);
        Patient patient = patientId == null ? null : service(ctx).findById(patientId).orElse(null);
        if (patient == null) {
            return listView(ctx, null, null, "Patient introuvable (id = " + id + ").");
        }
        ModelAndView mv = new ModelAndView("patient/fiche");
        mv.addObject("patient", patient);
        return mv;
    }

    @UrlMapping(url = "/patient-delete", method = "POST")
    public ModelAndView delete(ApplicationContext ctx, String id) {
        Long patientId = parseId(id);
        if (patientId == null) {
            return listView(ctx, null, null, "Identifiant invalide.");
        }
        try {
            service(ctx).deleteById(patientId);
            return listView(ctx, null, "Patient (id = " + patientId + ") supprimé.", null);
        } catch (Exception e) {
            return listView(ctx, null, null, rootMessage(e));
        }
    }

    @WebApi
    @UrlMapping(url = "/api/patients", method = "GET")
    public List<Patient> apiList(ApplicationContext ctx) {
        return service(ctx).findAll();
    }

    // ----------------------------------------------------------------

    private ModelAndView listView(ApplicationContext ctx, String q, String message, String erreur) {
        ModelAndView mv = new ModelAndView("patient/list");
        List<Patient> patients = service(ctx).search(q);
        mv.addObject("patients", patients);
        mv.addObject("total", patients.size());
        mv.addObject("q", q == null ? "" : q);
        mv.addObject("message", message);
        mv.addObject("erreur", erreur);
        return mv;
    }

    private ModelAndView formView(Patient patient, String erreur) {
        ModelAndView mv = new ModelAndView("patient/form");
        mv.addObject("patient", patient);
        mv.addObject("erreur", erreur);
        return mv;
    }

    private Long parseId(String id) {
        if (id == null || id.trim().isEmpty()) {
            return null;
        }
        try {
            return Long.parseLong(id.trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private String rootMessage(Throwable e) {
        Throwable t = e;
        while (t.getCause() != null && t.getCause() != t) {
            t = t.getCause();
        }
        return t.getMessage() != null ? t.getMessage() : t.toString();
    }
}
