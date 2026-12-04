unit Atlas.IDE.Designer.Forms.Contract.FormTexts;

// Vertrag zu Atlas.IDE.Designer.Forms.FormTexts (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    class function Create(const AComponent, AClassName, APath, AText, AGroup: string): TAtlasTextEntry; static;
    function HasFindings: Boolean;
  end;

  /// <summary>Logik von TAtlasFormTexts für das Hosting.</summary>
  IAtlasFormTexts = interface
    ['{CDD667B6-7B75-45F4-888B-E1EF29018B8F}']
    function ParseChecks(const AText: string): TAtlasTextChecks;
    function ParseSynonyms(const AText: string): TArray<TArray<string>>;
    function Excluded(const APath, AExcluded: string): Boolean;
    function Check(const AEntries: TArray<TAtlasTextEntry>; AChecks: TAtlasTextChecks;
      const ASynonyms: TArray<TArray<string>>): TArray<TAtlasTextEntry>;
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
