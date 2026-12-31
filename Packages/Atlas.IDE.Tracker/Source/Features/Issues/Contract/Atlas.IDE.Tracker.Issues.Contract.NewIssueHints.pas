/// <summary>Hinweise zu einem Fehlerbericht im Dialog „Issue anlegen“: Eingabe, Hinweise und Knöpfe als Vertrag
/// zwischen Dialog und Logik.</summary>
/// <remarks>
/// Hinweise zu einem Fehlerbericht im Dialog „Issue anlegen“ (#2646): Der Dialog gibt, was gerade in den Feldern steht
/// (TAtlasNewIssueHintInput), an IAtlasNewIssueHintRules und zeigt die Hinweise mit ihren Knöpfen; ein Knopf liefert
/// dieselbe Eingabe mit geändertem Text zurück. Die Prüfungen selbst stehen in Atlas.Text.IssueDraft.BugCheck, die
/// Logik dazwischen in Atlas.IDE.Tracker.Issues.Internals.NewIssueHints. Hinweise sperren nie etwas.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.NewIssueHints;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms;

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Hinweises; die Reihenfolge ist die im Dialog.</summary>
  TAtlasNewIssueHintKind = (
    /// <summary>Pflichtfeld der Vorlage ist leer; Detail ist seine Beschriftung. Knopf: zum Feld.</summary>
    FieldEmpty,
    /// <summary>Keine Version genannt; Detail ist die Version zum Einfügen ('' = ohne Knopf).</summary>
    VersionMissing,
    /// <summary>Kein Abschnitt Schritte (Knopf: Vorlage einfügen) bzw. nichts darin (Detail und Line; Knopf: dorthin).
    /// </summary>
    StepsMissing,
    /// <summary>Schritte ohne Nummern. Knopf: nummerieren.</summary>
    StepsUnnumbered,
    /// <summary>Erwartetes Verhalten fehlt, sonst wie StepsMissing.</summary>
    ExpectedMissing,
    /// <summary>Tatsächliches Verhalten fehlt, sonst wie StepsMissing.</summary>
    ActualMissing,
    /// <summary>Pfade, Benutzer- oder Rechnernamen; Detail ist die erste Zeile damit. Knopf: anonymisieren.</summary>
    PrivateData,
    /// <summary>In Ordnung: Schritte vorhanden und nummeriert. Ohne Knopf.</summary>
    StepsNumbered);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Hinweis mit dem, was sein Text nennt.</summary>
  TAtlasNewIssueHint = record
    Kind: TAtlasNewIssueHintKind;
    /// <summary>Siehe TAtlasNewIssueHintKind; '' ohne.</summary>
    Detail: string;
    /// <summary>Zeile (ab 1) der Überschrift, wenn der Abschnitt dasteht und leer ist; sonst 0.</summary>
    Line: Integer;
    /// <summary>Hinweis der Art AKind mit ADetail ohne Zeile.</summary>
    class function Create(AKind: TAtlasNewIssueHintKind; const ADetail: string): TAtlasNewIssueHint; static;
    /// <summary>Hinweis der Art AKind: Der Abschnitt AHeading in Zeile ALine ist leer.</summary>
    class function EmptySection(AKind: TAtlasNewIssueHintKind; const AHeading: string; ALine: Integer):
      TAtlasNewIssueHint; static;
    /// <summary>Steht der Abschnitt da, aber nichts darin?</summary>
    function IsEmptySection: Boolean;
    /// <summary>Hat der Hinweis einen Knopf?</summary>
    function Fixable: Boolean;
    /// <summary>Sieht der Hinweis im Dialog gleich aus? Die Zeile zählt nicht, sie wandert beim Tippen.</summary>
    function SameAs(const AOther: TAtlasNewIssueHint): Boolean;
  end;

  /// <summary>Was die Hinweise über Umgebung und Benutzer wissen; gilt, solange der Dialog offen ist.</summary>
  TAtlasNewIssueHintFacts = record
    /// <summary>Version des Plugins ("2.6.0").</summary>
    AtlasVersion: string;
    /// <summary>Name des aktiven Projekts ("Kunden"); '' ohne.</summary>
    ProjectName: string;
    /// <summary>Version aus den Projektoptionen ("1.4.0.0"); '' ohne Versionsinformationen.</summary>
    ProjectVersion: string;
    /// <summary>Wurzeln für das Anonymisieren (Arbeitskopie, Projektordner).</summary>
    Roots: TArray<string>;
    /// <summary>Benutzer- und Rechnernamen.</summary>
    Identity: TArray<string>;
    /// <summary>Eingefügte Abschnitte englisch statt deutsch.</summary>
    English: Boolean;
  end;

  /// <summary>Was gerade im Dialog steht.</summary>
  TAtlasNewIssueHintInput = record
    /// <summary>Gewählter Tracker mit Projekt.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Text der Liste „Typ“ (Typ bzw. Label).</summary>
    IssueType: string;
    /// <summary>Beschreibung; mit UsesForm unbenutzt.</summary>
    Text: string;
    /// <summary>Gewählte Vorlage; leer ohne.</summary>
    Form: TAtlasIssueForm;
    /// <summary>Die Felder der Vorlage ersetzen die Beschreibung (#2137).</summary>
    UsesForm: Boolean;
    /// <summary>Eingaben zu Form.Fields.</summary>
    Answers: TAtlasIssueFormAnswers;
    /// <summary>Feld-Id → Platzhalter; {version} an einem Feld der Vorlage heißt: Dort gehört die Version von Atlas
    /// hin.</summary>
    Mappings: TAtlasIssueFormMappings;
    Facts: TAtlasNewIssueHintFacts;
  end;

  /// <summary>Logik der Hinweise.</summary>
  IAtlasNewIssueHintRules = interface
    ['{7A1F0C35-4D8E-4B29-9E63-D2C5B8074A16}']
    /// <summary>Hinweise zu AInput in fester Reihenfolge; leer, wenn das Issue kein Fehler ist.</summary>
    function Hints(const AInput: TAtlasNewIssueHintInput): TArray<TAtlasNewIssueHint>;
    /// <summary>AInput, nachdem der Knopf zu AKind gewirkt hat (Text bzw. Answers geändert); unverändert bei
    /// FieldEmpty, StepsNumbered und einem leeren Abschnitt.</summary>
    function Fixed(const AInput: TAtlasNewIssueHintInput; AKind: TAtlasNewIssueHintKind): TAtlasNewIssueHintInput;
  end;

implementation

{ TAtlasNewIssueHint }

class function TAtlasNewIssueHint.Create(AKind: TAtlasNewIssueHintKind; const ADetail: string): TAtlasNewIssueHint;
begin
  Result.Kind := AKind;
  Result.Detail := ADetail;
  Result.Line := 0;
end;

class function TAtlasNewIssueHint.EmptySection(AKind: TAtlasNewIssueHintKind; const AHeading: string;
  ALine: Integer): TAtlasNewIssueHint;
begin
  Result := Create(AKind, AHeading);
  Result.Line := ALine;
end;

function TAtlasNewIssueHint.IsEmptySection: Boolean;
begin
  Result := Line > 0;
end;

function TAtlasNewIssueHint.Fixable: Boolean;
begin
  Result := (Kind <> TAtlasNewIssueHintKind.StepsNumbered) and
    ((Kind <> TAtlasNewIssueHintKind.VersionMissing) or (Detail <> ''));
end;

function TAtlasNewIssueHint.SameAs(const AOther: TAtlasNewIssueHint): Boolean;
begin
  Result := (Kind = AOther.Kind) and (Detail = AOther.Detail) and (IsEmptySection = AOther.IsEmptySection);
end;

end.
