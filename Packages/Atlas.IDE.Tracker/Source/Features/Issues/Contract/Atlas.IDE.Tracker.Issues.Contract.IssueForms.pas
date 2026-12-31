/// <summary>Issue-Vorlagen von GitHub als Datentypen: Formular, Felder, Antworten, Vorbelegung und Adresse für den
/// Browser.</summary>
/// <remarks>
/// Issue-Vorlagen von GitHub (#2137) als Datentypen zwischen Logik (Atlas.IDE.Tracker.Issues.Internals.IssueForms) und
/// dem Dialog „Issue anlegen“: Formular, Felder, Antworten, Vorbelegung und Adresse für „Im Browser
/// fortsetzen“.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueForms;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TAtlasIssueFormKind = (Markdown, Input, Textarea, Dropdown, Checkboxes);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Feld eines Formulars (body).</summary>
  TAtlasIssueFormField = record
    Kind: TAtlasIssueFormKind;
    /// <summary>id; '' ohne (dann keine Vorbelegung über Kennung und kein Wert in der Adresse).</summary>
    Id: string;
    /// <summary>attributes.label.</summary>
    Caption: string;
    Description: string;
    Placeholder: string;
    /// <summary>attributes.value: Vorgabe bei input/textarea, Text bei markdown.</summary>
    Value: string;
    /// <summary>attributes.render (textarea): Sprache des Codeblocks; '' = Markdown.</summary>
    Render: string;
    /// <summary>dropdown und checkboxes: Optionen.</summary>
    Options: TArray<string>;
    /// <summary>checkboxes: Pflicht je Option.</summary>
    OptionRequired: TArray<Boolean>;
    /// <summary>validations.required.</summary>
    Required: Boolean;
    /// <summary>dropdown: mehrere Optionen wählbar.</summary>
    Multiple: Boolean;
    /// <summary>dropdown: attributes.default; -1 ohne.</summary>
    DefaultIndex: Integer;
    /// <summary>Leeres Feld der Art AKind ohne Auswahlwerte.</summary>
    class function Create(AKind: TAtlasIssueFormKind): TAtlasIssueFormField; static;
    /// <summary>Feld nimmt eine Eingabe (alles außer markdown).</summary>
    function Editable: Boolean;
  end;

  /// <summary>Eine Vorlage aus .github/ISSUE_TEMPLATE.</summary>
  TAtlasIssueForm = record
    /// <summary>Dateiname ohne Pfad ("1-fehler.yml"); für ?template=.</summary>
    FileName: string;
    /// <summary>name; ohne Namen der Dateiname.</summary>
    Name: string;
    /// <summary>description (Formular) bzw. about (Markdown).</summary>
    About: string;
    /// <summary>title: Vorgabe bzw. Präfix des Titels ("Fehler: ").</summary>
    TitlePrefix: string;
    Labels: TArray<string>;
    Assignees: TArray<string>;
    /// <summary>Projekte „owner/nummer“.</summary>
    Projects: TArray<string>;
    /// <summary>type: Issue-Typ; '' ohne.</summary>
    IssueType: string;
    Fields: TArray<TAtlasIssueFormField>;
    /// <summary>Markdown-Vorlage: Body ist der Text der Beschreibung, Fields bleibt leer.</summary>
    IsMarkdown: Boolean;
    Body: string;
    /// <summary>Text, den Atlas nicht lesen kann: nur „Im Browser fortsetzen“.</summary>
    Unsupported: Boolean;
    /// <summary>Leeres Formular ohne Felder, Labels und Zuständige.</summary>
    class function Empty: TAtlasIssueForm; static;
    /// <summary>ATitle ohne das Präfix der Vorlage.</summary>
    function WithoutPrefix(const ATitle: string): string;
  end;

  /// <summary>Eingabe zu einem Feld: Text (input, textarea) bzw. gewählte Optionen (dropdown, checkboxes).
  /// </summary>
  TAtlasIssueFormAnswer = record
    Text: string;
    Chosen: TArray<Integer>;
    /// <summary>Ist die Auswahl AIndex angekreuzt bzw. gewählt?</summary>
    function Has(AIndex: Integer): Boolean;
  end;

  TAtlasIssueFormAnswers = TArray<TAtlasIssueFormAnswer>;

  /// <summary>Was Atlas zur Vorbelegung weiß.</summary>
  TAtlasIssueFormFacts = record
    /// <summary>Version des Plugins.</summary>
    Version: string;
    /// <summary>"Delphi 13 (64-Bit-IDE)".</summary>
    Ide: string;
    /// <summary>Codeausschnitt ohne Codeblock; '' ohne.</summary>
    Code: string;
    /// <summary>Fundstelle bzw. Befunde als Markdown (Beschreibung von #1268).</summary>
    Finding: string;
    /// <summary>Exception bzw. Leck mit Stapel als Text ohne Markdown (#2643); '' ohne.</summary>
    Stack: string;
  end;

  /// <summary>Feld-Id → Text mit Platzhaltern.</summary>
  TAtlasIssueFormMapping = record
    Id: string;
    Value: string;
    /// <summary>Zuordnung des Werts AValue zum Feld AId.</summary>
    class function Create(const AId, AValue: string): TAtlasIssueFormMapping; static;
  end;

  TAtlasIssueFormMappings = TArray<TAtlasIssueFormMapping>;

  /// <summary>Datei aus dem Vorlagenordner: Name ohne Pfad und Text.</summary>
  TAtlasIssueFormFile = record
    Name: string;
    Text: string;
    /// <summary>Datei mit Namen AName und Inhalt AText.</summary>
    class function Create(const AName, AText: string): TAtlasIssueFormFile; static;
  end;

  /// <summary>Was „Im Browser fortsetzen“ mitgibt.</summary>
  TAtlasIssueFormLink = record
    /// <summary>Seite des Repositorys ("https://github.com/owner/repo").</summary>
    Repository: string;
    /// <summary>Dateiname der Vorlage; '' = leeres Issue.</summary>
    Template: string;
    Title: string;
    /// <summary>Beschreibung (ohne Formular); '' = keine.</summary>
    Body: string;
    Labels: TArray<string>;
    Assignees: TArray<string>;
    Projects: TArray<string>;
    /// <summary>Titel des Meilensteins; '' ohne.</summary>
    Milestone: string;
    IssueType: string;
    /// <summary>Werte der Formularfelder nach Id.</summary>
    Fields: TAtlasIssueFormMappings;
    /// <summary>Leere Adresse ohne Labels, Zuständige und Felder.</summary>
    class function Empty: TAtlasIssueFormLink; static;
  end;

implementation

uses
  System.StrUtils;

{ TAtlasIssueFormField }

class function TAtlasIssueFormField.Create(AKind: TAtlasIssueFormKind): TAtlasIssueFormField;
begin
  Result := Default(TAtlasIssueFormField);
  Result.Kind := AKind;
  Result.Options := nil;
  Result.OptionRequired := nil;
  Result.DefaultIndex := -1;
end;

function TAtlasIssueFormField.Editable: Boolean;
begin
  Result := Kind <> TAtlasIssueFormKind.Markdown;
end;

{ TAtlasIssueForm }

class function TAtlasIssueForm.Empty: TAtlasIssueForm;
begin
  Result := Default(TAtlasIssueForm);
  Result.Labels := nil;
  Result.Assignees := nil;
  Result.Projects := nil;
  Result.Fields := nil;
end;

function TAtlasIssueForm.WithoutPrefix(const ATitle: string): string;
begin
  Result := ATitle;
  if (Trim(TitlePrefix) <> '') and StartsText(TitlePrefix, ATitle) then
  begin
    Result := Copy(ATitle, Length(TitlePrefix) + 1, MaxInt);
  end;
end;

{ TAtlasIssueFormAnswer }

function TAtlasIssueFormAnswer.Has(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex in Chosen do
  begin
    if mIndex = AIndex then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasIssueFormMapping }

class function TAtlasIssueFormMapping.Create(const AId, AValue: string): TAtlasIssueFormMapping;
begin
  Result.Id := AId;
  Result.Value := AValue;
end;

{ TAtlasIssueFormFile }

class function TAtlasIssueFormFile.Create(const AName, AText: string): TAtlasIssueFormFile;
begin
  Result.Name := AName;
  Result.Text := AText;
end;

{ TAtlasIssueFormLink }

class function TAtlasIssueFormLink.Empty: TAtlasIssueFormLink;
begin
  Result := Default(TAtlasIssueFormLink);
  Result.Labels := nil;
  Result.Assignees := nil;
  Result.Projects := nil;
  Result.Fields := nil;
end;

end.
