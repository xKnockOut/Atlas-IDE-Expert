/// <summary>Abschnitt „Doku“ des Reiters „Atlas“ ohne VCL und OTA: Typen und Routinen der Unit mit ihrer
/// Kurzdoku.</summary>
/// <remarks>
/// Abschnitt „Doku“ des Reiters „Atlas“ (#2654), ohne VCL und OTA: aus der Antwort von atlas/docPage {unit} (#2429)
/// je Typ und freier Routine eine Zeile mit Art; ohne Kurzdoku mit Hinweiszeichen und „ohne Doku“. Darüber „n von m
/// dokumentiert“. Doppelklick springt an die Deklaration. Kennt der Server die Unit nicht oder antwortet er nicht,
/// steht dort ein Hinweis.</remarks>
unit Atlas.IDE.Help.UnitDocs.Profile;

interface

uses
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  TAtlasHelpDocsProfile = record
  public const
    cSectionId = 'docs';
    cOrder = 50;
    cMethod = 'atlas/docPage';
  public
    /// <summary>Parameter von atlas/docPage für die Unit der Datei AFileName.</summary>
    class function Params(const AFileName: string): string; static;
    /// <summary>Block aus der Antwort AJson ('' ohne); AAnswered: Kam eine Antwort?</summary>
    class function Block(const AJson: string; AAnswered: Boolean): TAtlasUnitProfileBlock; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TProfileText = (Title, NoServer, NotFound, Summary, Undocumented, Empty);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TProfileText] of string = (
    ('Doku',
     'Keine Antwort des Atlas-Servers.',
     'Die Unit steht nicht in der Doku des Servers.',
     '%d von %d dokumentiert',
     '%s · ohne Doku',
     'Keine Typen und Routinen.'),
    ('Docs',
     'No answer from the Atlas server.',
     'The unit is not in the server''s docs.',
     '%d of %d documented',
     '%s · undocumented',
     'No types and routines.'));

function Text(AId: TProfileText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

/// <summary>Zeile 0-basiert aus "line" (1-basiert); -1 ohne.</summary>
function LineOf(AObject: TJSONObject): Integer;
begin
  Result := TJsonRead.IntOr(AObject, 'line', 0) - 1;
end;

/// <summary>Zeilen aus dem Feld AName (Liste von Einträgen); ADocumented zählt die mit Kurzdoku.</summary>
procedure AddEntries(APage: TJSONObject; const AName: string; AItems: TList<TAtlasUnitProfileItem>;
  var ADocumented: Integer);
var
  mList: TJSONValue;
  mEntry: TJSONValue;
  mObject: TJSONObject;
  mKind: string;
begin
  mList := APage.GetValue(AName);
  if not (mList is TJSONArray) then
  begin
    Exit;
  end;
  for mEntry in TJSONArray(mList) do
  begin
    if not (mEntry is TJSONObject) then
    begin
      Continue;
    end;
    mObject := TJSONObject(mEntry);
    mKind := TJsonRead.StrictText(mObject, 'kind');
    if TJsonRead.StrictText(mObject, 'summary') <> '' then
    begin
      Inc(ADocumented);
      AItems.Add(TAtlasUnitProfileItem.Create(TJsonRead.StrictText(mObject, 'name'), mKind, TAtlasUnitProfileMark.None, '',
        LineOf(mObject), 0));
    end
    else
    begin
      AItems.Add(TAtlasUnitProfileItem.Create(TJsonRead.StrictText(mObject, 'name'), Format(Text(TProfileText.Undocumented),
        [mKind]), TAtlasUnitProfileMark.Hint, '', LineOf(mObject), 0));
    end;
  end;
end;

/// <summary>Block aus der Seite APage.</summary>
function PageBlock(APage: TJSONObject): TAtlasUnitProfileBlock;
var
  mItems: TList<TAtlasUnitProfileItem>;
  mDocumented: Integer;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := Text(TProfileText.Title);
  mDocumented := 0;
  mItems := TList<TAtlasUnitProfileItem>.Create;
  try
    AddEntries(APage, 'types', mItems, mDocumented);
    AddEntries(APage, 'routines', mItems, mDocumented);
    Result.Items := mItems.ToArray;
  finally
    mItems.Free;
  end;
  if Result.Items = nil then
  begin
    Result.Summary := Text(TProfileText.Empty);
    Exit;
  end;
  Result.Summary := Format(Text(TProfileText.Summary), [mDocumented, Length(Result.Items)]);
end;

{ TAtlasHelpDocsProfile }

class function TAtlasHelpDocsProfile.Params(const AFileName: string): string;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('unit', ChangeFileExt(ExtractFileName(AFileName), ''));
    Result := mParams.ToJSON([]);
  finally
    mParams.Free;
  end;
end;

class function TAtlasHelpDocsProfile.Block(const AJson: string; AAnswered: Boolean): TAtlasUnitProfileBlock;
var
  mValue: TJSONValue;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := Text(TProfileText.Title);
  if not AAnswered then
  begin
    Result.Summary := Text(TProfileText.NoServer);
    Exit;
  end;
  mValue := nil;
  if AJson <> '' then
  begin
    mValue := TJSONValue.ParseJSONValue(AJson);
  end;
  try
    if mValue is TJSONObject then
    begin
      Result := PageBlock(TJSONObject(mValue));
    end
    else
    begin
      Result.Summary := Text(TProfileText.NotFound);
    end;
  finally
    mValue.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Help.UnitDocs.Profile', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
