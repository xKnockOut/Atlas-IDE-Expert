/// <summary>Vertrag des Features Settings: was die Seite „Prüfregeln“ im Optionsdialog von außen braucht.</summary>
/// <remarks>Dateien, Server und Fenster erreicht die Seite nur über diese Haken; die Shell setzt sie.</remarks>
unit Atlas.IDE.Rules.Settings.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Was der Abschnitt „Prüfregeln“ von der IDE-Schicht braucht; nicht gesetzte Haken lassen ihren Knopf
  /// gesperrt.</summary>
  TAtlasRulesChecksHooks = record
    /// <summary>„Projekt-Prüfregeln bearbeiten …“ bzw. „Globale Prüfregeln bearbeiten …“.</summary>
    OpenProject: TProc;
    OpenGlobal: TProc;
    /// <summary>Stand der Baseline des aktiven Projekts als Text; neu erzeugen und löschen liefern danach den
    /// Stand oder die Meldung.</summary>
    BaselineInfo: TFunc<string>;
    BaselineUpdate: TFunc<string>;
    BaselineDelete: TFunc<string>;
    /// <summary>Unterdrückungen je Regel als Zeilen.</summary>
    Suppressions: TFunc<TArray<string>>;
    /// <summary>„Muster erkennen …“ (#2614): Auswertung und Dialog; nicht gesetzt = Knopf gesperrt.</summary>
    Patterns: TProc;
    /// <summary>Ansicht „Baseline“ (#2606) öffnen; nicht gesetzt = Knopf gesperrt.</summary>
    BaselineView: TProc;
    /// <summary>Rückfrage vor dem Löschen; nil = Dialog mit Ja/Nein.</summary>
    Confirm: TFunc<string, Boolean>;
  end;

implementation

end.
