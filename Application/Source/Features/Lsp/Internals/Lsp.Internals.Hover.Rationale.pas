/// <summary>Begründungen im Hover (#1123): Markdown, Klartext und Abschnitte der strukturierten Doku.</summary>
/// <remarks>Ausgabe als Markdown, Klartext und als Abschnitte "rationale" der strukturierten Doku (#654), je
/// Eintrag ein Abschnitt mit der Marke als Name:
///   - ADR-0007 mit passender Datei im ADR-Ordner wird ein Verweis (ref) mit
///     Fundort, den das Plugin in der IDE öffnet; ohne Datei bleibt er Text.
///   - #312 wird ein Link "issue:312"; das Plugin löst ihn über den Tracker
///     der Willkommensseite (#765) auf, ohne Tracker ist er nicht anklickbar.
///   - URLs werden Links.
/// Gesammelt und ausgewählt werden die Begründungen in Atlas.Common.Semantics.Rationale.</remarks>
unit Lsp.Internals.Hover.Rationale;

interface

uses
  System.JSON,
  Atlas.Common.Rationale.Contract;

type
  /// <summary>Darstellung der Begründungen im Hover.</summary>
  THoverRationale = class
  public const
    cSectionKind = 'rationale';
    /// <summary>Ziel eines Issue-Links: issue:312.</summary>
    cIssuePrefix = 'issue:';
  public
    /// <summary>Je Eintrag ein Abschnitt "rationale" an ASections; Verweise auf ADR-Dateien aus AAdrFiles.
    /// </summary>
    class procedure AddSections(ASections: TJSONArray; const AEntries: TArray<TRationaleEntry>;
      const AAdrFiles: TArray<string>); static;
    /// <summary>"**Begründung**" mit je einer Zeile "- **WHY:** Text"; '' ohne Einträge.</summary>
    class function ToMarkdown(const AEntries: TArray<TRationaleEntry>): string; static;
    /// <summary>"Begründung" mit je einer Zeile "WHY: Text"; '' ohne Einträge.</summary>
    class function ToPlainText(const AEntries: TArray<TRationaleEntry>): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Rationale.References,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRationaleText = (Rationale, Rationale2);

const
  cTexts: array[TRationaleText] of TAtlasText = (
    (De: '**Begründung**' + #10;
     En: '**Rationale**' + #10),
    (De: 'Begründung'; En: 'Rationale'));

{$SCOPEDENUMS OFF}

{ THoverRationale }

function TextRun(const AText: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', 'text');
  Result.AddPair('text', AText);
end;

function LinkRun(const ALink: TRationaleLink; const AText: string; const AAdrFiles: TArray<string>): TJSONObject;
var
  mFile: string;
begin
  case ALink.Kind of
    TRationaleLinkKind.Adr:
      begin
        mFile := TRationaleReferences.AdrFile(ALink.Key, AAdrFiles);
        if mFile = '' then
        begin
          Exit(TextRun(AText));
        end;
        Result := TJSONObject.Create;
        Result.AddPair('kind', 'ref');
        Result.AddPair('text', AText);
        Result.AddPair('target', AText);
        Result.AddPair('name', AText);
        Result.AddPair('file', mFile);
        Result.AddPair('line', TJSONNumber.Create(0));
        Result.AddPair('character', TJSONNumber.Create(0));
      end;
    TRationaleLinkKind.Issue:
      begin
        Result := TJSONObject.Create;
        Result.AddPair('kind', 'link');
        Result.AddPair('text', AText);
        Result.AddPair('target', THoverRationale.cIssuePrefix + ALink.Key);
      end;
  else
    Result := TJSONObject.Create;
    Result.AddPair('kind', 'link');
    Result.AddPair('text', AText);
    Result.AddPair('target', ALink.Key);
  end;
end;

class procedure THoverRationale.AddSections(ASections: TJSONArray; const AEntries: TArray<TRationaleEntry>;
  const AAdrFiles: TArray<string>);
var
  mEntry: TRationaleEntry;
  mLink: TRationaleLink;
  mSection: TJSONObject;
  mRuns: TJSONArray;
  mPos: Integer;
begin
  for mEntry in AEntries do
  begin
    mSection := TJSONObject.Create;
    mSection.AddPair('kind', cSectionKind);
    mSection.AddPair('name', mEntry.Marker);
    mSection.AddPair('line', TJSONNumber.Create(mEntry.Line));
    mRuns := TJSONArray.Create;
    mPos := 0;
    for mLink in TRationaleReferences.Find(mEntry.Text) do
    begin
      if mLink.Start > mPos then
      begin
        mRuns.AddElement(TextRun(Copy(mEntry.Text, mPos + 1, mLink.Start - mPos)));
      end;
      mRuns.AddElement(LinkRun(mLink, Copy(mEntry.Text, mLink.Start + 1, mLink.Length), AAdrFiles));
      mPos := mLink.Start + mLink.Length;
    end;
    if mPos < Length(mEntry.Text) then
    begin
      mRuns.AddElement(TextRun(Copy(mEntry.Text, mPos + 1, MaxInt)));
    end;
    mSection.AddPair('runs', mRuns);
    ASections.AddElement(mSection);
  end;
end;

class function THoverRationale.ToMarkdown(const AEntries: TArray<TRationaleEntry>): string;
var
  mEntry: TRationaleEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := cTexts[TRationaleText.Rationale].Text;
  for mEntry in AEntries do
  begin
    Result := Result + #10 + '- **' + mEntry.Marker + ':** ' + mEntry.Text;
  end;
end;

class function THoverRationale.ToPlainText(const AEntries: TArray<TRationaleEntry>): string;
var
  mEntry: TRationaleEntry;
begin
  Result := '';
  if Length(AEntries) = 0 then
  begin
    Exit;
  end;
  Result := cTexts[TRationaleText.Rationale2].Text;
  for mEntry in AEntries do
  begin
    Result := Result + #10 + mEntry.Marker + ': ' + mEntry.Text;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Internals.Hover.Rationale', cTexts);

end.
