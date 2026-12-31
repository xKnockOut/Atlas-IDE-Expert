/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormTexts: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormTexts (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FormTexts;

interface

type
{$SCOPEDENUMS ON}
  TAtlasTextCheck = (Accelerators, Variants, Truncated, Whitespace, LabelColon);
{$SCOPEDENUMS OFF}

  TAtlasTextChecks = set of TAtlasTextCheck;

  TAtlasTextFinding = record
    Check: TAtlasTextCheck;
    /// <summary>Bei Tastenkürzeln der Buchstabe und die andere Komponente, bei Schreibweisen die anderen.</summary>
    Detail: string;
  end;

  TAtlasTextEntry = record
    Component: string;
    ClassName: string;
    /// <summary>Eigenschaft als Pfad: Caption, EditLabel.Caption, Columns[2].Title.Caption, Items[3].</summary>
    Path: string;
    Text: string;
    /// <summary>Gruppe für Tastenkürzel (Parent, Menüebene); leer ohne Prüfung.</summary>
    Group: string;
    /// <summary>Label vor einem Eingabefeld (FocusControl).</summary>
    NeedsColon: Boolean;
    /// <summary>Vom Plugin gemessen: Text breiter als der Platz.</summary>
    Truncated: Boolean;
    Findings: TArray<TAtlasTextFinding>;
    /// <summary>Text AText der Eigenschaft APath der Komponente AComponent (Klasse AClassName) in der Gruppe
    /// AGroup.</summary>
    class function Create(const AComponent, AClassName, APath, AText, AGroup: string): TAtlasTextEntry; static;
    /// <summary>Hat der Eintrag Hinweise?</summary>
    function HasFindings: Boolean;
  end;

  /// <summary>Logik von TAtlasFormTexts für das Hosting.</summary>
  IAtlasFormTexts = interface
    /// <summary>„accelerators, variants, truncated, whitespace, labelColon“; Unbekanntes wird übergangen.</summary>
    ['{CDD667B6-7B75-45F4-888B-E1EF29018B8F}']
    function ParseChecks(const AText: string): TAtlasTextChecks;
    /// <summary>Gruppen durch „;“, Begriffe durch „,“ getrennt; Gruppen mit weniger als zwei Begriffen
    /// entfallen.</summary>
    function ParseSynonyms(const AText: string): TArray<TArray<string>>;
    /// <summary>Steht der erste Teil des Pfads (ohne Index) in AExcluded (durch Komma getrennt)?</summary>
    function Excluded(const APath, AExcluded: string): Boolean;
    /// <summary>Kopie von AEntries mit den Hinweisen der eingeschalteten Prüfungen.</summary>
    function Check(const AEntries: TArray<TAtlasTextEntry>; AChecks: TAtlasTextChecks;
      const ASynonyms: TArray<TArray<string>>): TArray<TAtlasTextEntry>;
    /// <summary>Freitext in Komponente, Klasse, Eigenschaft oder Text; mit AOnlyFindings nur Einträge mit
    /// Hinweis.</summary>
    function Matches(const AEntry: TAtlasTextEntry; const AFilter: string;
      AOnlyFindings: Boolean): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character;


{ TAtlasTextEntry }

class function TAtlasTextEntry.Create(const AComponent, AClassName, APath, AText, AGroup: string): TAtlasTextEntry;
begin
  Result.Component := AComponent;
  Result.ClassName := AClassName;
  Result.Path := APath;
  Result.Text := AText;
  Result.Group := AGroup;
  Result.NeedsColon := False;
  Result.Truncated := False;
  Result.Findings := nil;
end;

function TAtlasTextEntry.HasFindings: Boolean;
begin
  Result := Length(Findings) > 0;
end;

end.
