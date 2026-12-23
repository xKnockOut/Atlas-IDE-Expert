/// <summary>Verträge des Minimalfalls zu einem Fehlalarm (#2604): Stufen, Eingaben, Rückrufe und Ergebnis.</summary>
/// <remarks>
/// Verträge des Minimalfalls zu einem Fehlalarm (#2604): Aus einer Unit, in der eine Prüfregel anschlägt, wird ein
/// kleiner, nachvollziehbarer Fall, der die Regel weiter auslöst. Die Stufen laufen nacheinander und werden nur
/// behalten, solange die Regel im Ergebnis weiter anschlägt:
///   Stubs       Deklarationen aus anderen Units des Projekts kommen als Stummel in den Fall.
///   Reduce      Deklarationen, Mitglieder, uses-Einträge und Anweisungen entfallen, solange die Regel anschlägt.
///   Comments    Kommentare und Bereiche ({$REGION}) entfallen.
///   Strings     Zeichenketten werden zu 'x', auch in Direktiven ({$MESSAGE}); GUIDs bleiben gültig. Freier Text hinter
///               {$ELSE} und {$ENDIF} entfällt.
///   Names       Bezeichner des Projekts werden neutral (TA, B, C1), ebenso eigene Bedingungssymbole (SYMBOL1) und
///               Dateinamen in Direktiven (File1.inc); die von Compiler, RTL, VCL und Bibliotheken bleiben.
/// Die Prüfung "schlägt die Regel noch an?" reicht der Aufrufer als Rückruf herein; die Logik kennt weder Regeln noch
/// Index.</remarks>
unit Atlas.Common.Findings.MinimalCase.Contract;

interface

type
  /// <summary>Schlägt die Regel im Text weiter an (und entsteht dabei kein neuer Fehler)?</summary>
  TMinimalCaseCheck = reference to function(const AText: string): Boolean;

  /// <summary>Ist der Bezeichner einer der RTL, VCL oder einer Bibliothek (bleibt beim Neutralisieren)?</summary>
  TMinimalCaseIsLibraryName = reference to function(const AName: string): Boolean;

  /// <summary>Text mit Stummeln für Units des Projekts, die der Text einbindet; ohne Änderung der Text selbst.
  /// </summary>
  TMinimalCaseStubber = reference to function(const AText: string): string;

  /// <summary>Stufen des Minimalfalls in der Reihenfolge, in der sie laufen.</summary>
  TMinimalCaseStep = (Stubs, Reduce, Comments, Strings, Names);

  TMinimalCaseSteps = set of TMinimalCaseStep;

  TMinimalCaseOptions = record
    /// <summary>Comments, Strings und Names ausführen.</summary>
    Neutralize: Boolean;
    /// <summary>Obergrenze der Prüfungen beim Verkleinern; 0 = Vorgabe.</summary>
    MaxChecks: Integer;
    /// <summary>Obergrenze der Zeit beim Verkleinern in Millisekunden; 0 = Vorgabe.</summary>
    MaxMilliseconds: Integer;
    /// <summary>Name der Routine des Befunds ("TKunde.Speichern"; ohne Groß-/Kleinschreibung); kein
    /// Verkleinerungsschritt entfernt sie ganz. '' = keine geschützt (der Befund steht in keiner Routine).</summary>
    AnchorRoutine: string;
    /// <summary>Vorgaben: Neutralisieren an, Grenzen Vorgabe, keine geschützte Routine.</summary>
    class function Default: TMinimalCaseOptions; static;
  end;

  TMinimalCaseResult = record
    /// <summary>Der Fall. Ist FiresStill False, der unveränderte Ausgangstext.</summary>
    Text: string;
    /// <summary>Schlägt die Regel in Text an? False: Die Regel hängt an mehr als der einen Unit.</summary>
    FiresStill: Boolean;
    /// <summary>Das Verkleinern lief bis zu einem Stand, in dem sich nichts mehr entfernen lässt (nicht wegen der
    /// Grenzen abgebrochen).</summary>
    Reduced: Boolean;
    /// <summary>Stufen, die angewendet wurden.</summary>
    Applied: TMinimalCaseSteps;
    /// <summary>Stufen, die die Regel zerstört hätten und deshalb ganz oder zum Teil unterblieben (Names bei
    /// Namensregeln). Strings steht auch in Applied, wenn nur die Formatketten im Original stehen, Names, wenn nur
    /// die Bezeichner oder nur Bedingungssymbole und Dateinamen im Original stehen.</summary>
    Kept: TMinimalCaseSteps;
    /// <summary>Zahl der Prüfungen beim Verkleinern und Neutralisieren.</summary>
    Checks: Integer;
    OriginalLines: Integer;
    Lines: Integer;
  end;

const
  /// <summary>Vorgabe für TMinimalCaseOptions.MaxChecks.</summary>
  cMinimalCaseMaxChecks = 600;
  /// <summary>Vorgabe für TMinimalCaseOptions.MaxMilliseconds.</summary>
  cMinimalCaseMaxMilliseconds = 20000;

implementation

{ TMinimalCaseOptions }

class function TMinimalCaseOptions.Default: TMinimalCaseOptions;
begin
  Result.Neutralize := True;
  Result.MaxChecks := cMinimalCaseMaxChecks;
  Result.MaxMilliseconds := cMinimalCaseMaxMilliseconds;
  Result.AnchorRoutine := '';
end;

end.
