/// <summary>Abschnitt „Abhängigkeiten“ des Reiters „Atlas“ ohne VCL und OTA: Zusammenfassung, Zyklus, Zeilen je
/// Unit.</summary>
/// <remarks>
/// Abschnitt „Abhängigkeiten“ des Reiters „Atlas“ (#2654), ohne VCL und OTA: „bindet n ein · eingebunden von m“,
/// Zyklus mit Pfad; Zeilen für die eingebundenen Units (Zyklus, ungenutzt, sonst ohne Zeichen; Sprung an den
/// uses-Eintrag) und die verwendenden (Sprung an deren uses-Eintrag, ohne Fundstelle an den Anfang der Unit).
/// Ohne Antwort ein Block mit Hinweis.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Profile;

interface

uses
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasUnitRelationsProfile = record
  public const
    cSectionId = 'dependencies';
    cOrder = 40;
  public
    /// <summary>Block „Abhängigkeiten“ aus ARelations; ohne Antwort (AAnswered False) ein Block mit Hinweis.</summary>
    class function Block(const ARelations: TAtlasUnitRelations; AAnswered: Boolean): TAtlasUnitProfileBlock; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TProfileText = (NoServer, Title, Summary, Cycle, NotIndexed, InInterface, InImplementation, UsedBy, Unused);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TProfileText] of string = (
    ('Keine Antwort des Atlas-Servers.',
     'Abhängigkeiten',
     'bindet %d ein · eingebunden von %d',
     'Zyklus: %s',
     'Die Unit steht nicht im Index des Servers.',
     'interface',
     'implementation',
     'verwendet sie',
     'ungenutzt'),
    ('No answer from the Atlas server.',
     'Dependencies',
     'uses %d · used by %d',
     'Cycle: %s',
     'The unit is not in the server index.',
     'interface',
     'implementation',
     'uses it',
     'unused'));

function Text(AId: TProfileText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

/// <summary>Zeile 0 mit Datei, sonst -1 (kein Sprung).</summary>
function NoLineWithout(const AFileName: string): Integer;
begin
  Result := -1;
  if AFileName <> '' then
  begin
    Result := 0;
  end;
end;

function UsesItem(const ARelation: TAtlasUnitRelation): TAtlasUnitProfileItem;
var
  mMark: TAtlasUnitProfileMark;
  mDetail: string;
begin
  mMark := TAtlasUnitProfileMark.None;
  mDetail := Text(TProfileText.InImplementation);
  if ARelation.InInterface then
  begin
    mDetail := Text(TProfileText.InInterface);
  end;
  if ARelation.Cycle then
  begin
    mMark := TAtlasUnitProfileMark.Cycle;
  end
  else if ARelation.Unused then
  begin
    mMark := TAtlasUnitProfileMark.Hint;
    mDetail := Text(TProfileText.Unused);
  end;
  Result := TAtlasUnitProfileItem.Create(ARelation.Name, mDetail, mMark, ARelation.LocationFile, ARelation.Line,
    ARelation.Character);
end;

function UsedByItem(const ARelation: TAtlasUnitRelation): TAtlasUnitProfileItem;
begin
  // Ohne Fundstelle an den Anfang der verwendenden Unit; ohne Datei kein Sprung.
  if ARelation.LocationFile <> '' then
  begin
    Result := TAtlasUnitProfileItem.Create(ARelation.Name, Text(TProfileText.UsedBy), TAtlasUnitProfileMark.Info,
      ARelation.LocationFile, ARelation.Line, ARelation.Character);
    Exit;
  end;
  Result := TAtlasUnitProfileItem.Create(ARelation.Name, Text(TProfileText.UsedBy), TAtlasUnitProfileMark.Info,
    ARelation.FileName, NoLineWithout(ARelation.FileName), 0);
end;

{ TAtlasUnitRelationsProfile }

class function TAtlasUnitRelationsProfile.Block(const ARelations: TAtlasUnitRelations;
  AAnswered: Boolean): TAtlasUnitProfileBlock;
var
  mRelation: TAtlasUnitRelation;
  mItems: TList<TAtlasUnitProfileItem>;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := Text(TProfileText.Title);
  if not AAnswered then
  begin
    Result.Summary := Text(TProfileText.NoServer);
    Exit;
  end;
  if not ARelations.Found then
  begin
    Result.Summary := Text(TProfileText.NotIndexed);
    Exit;
  end;
  Result.Summary := Format(Text(TProfileText.Summary), [Length(ARelations.Uses_), Length(ARelations.UsedBy)]);
  if ARelations.InCycle and (ARelations.CyclePath <> '') then
  begin
    Result.Summary := Result.Summary + sLineBreak + Format(Text(TProfileText.Cycle), [ARelations.CyclePath]);
  end;
  mItems := TList<TAtlasUnitProfileItem>.Create;
  try
    for mRelation in ARelations.Uses_ do
    begin
      mItems.Add(UsesItem(mRelation));
    end;
    for mRelation in ARelations.UsedBy do
    begin
      mItems.Add(UsedByItem(mRelation));
    end;
    Result.Items := mItems.ToArray;
  finally
    mItems.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Analysis.UnitRelations.Profile', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
