/// <summary>Umbenannte Plugin-Einstellungen übernehmen: Werte unter früheren Namen (x-renamedFrom) auf den neuen Namen
/// kopieren.</summary>
/// <remarks>
/// Umbenannte Plugin-Einstellungen übernehmen (#1280), ohne VCL und ohne
/// Registry. Grundlage ist x-renamedFrom im Plugin-Katalog: frühere Namen in
/// TAtlasPluginSettings.Load/Save (Registry), unter denen derselbe Wert
/// unverändert gespeichert war. Anders als x-formerKeys, das auch umgerechnete
/// Werte meint (hints.xmlDocFull → hints.xmlDocExpand) und nur der Import
/// auswertet, darf hier ohne Sondercode kopiert werden. Je früherem Namen mit
/// Wert:
/// - neuer Name ohne Wert: Wert übernehmen, alten entfernen (Übernommen);
/// - neuer Name mit Wert: der neue gilt, der alte wird entfernt (Verworfen);
/// - Wert der falschen Art (Text statt Zahl o. ä.): alten entfernen (Ungültig).
/// Danach steht kein früherer Name mehr in der Ablage, ein zweiter Start findet
/// nichts. Die Ergebnisse protokolliert der Aufrufer, eine Zeile je Übernahme.
/// </remarks>
unit Atlas.Plugin.Settings.Renames;

interface

uses
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Contract.Store;

type
  TAtlasSettingsRenameOutcome = (srMoved, srSuperseded, srInvalid);

  TAtlasSettingsRename = record
    /// <summary>Früherer Name in der Ablage (x-renamedFrom).</summary>
    OldName: string;
    /// <summary>Früherer Schlüssel für das Protokoll: erster Eintrag von x-formerKeys, sonst OldName.</summary>
    OldKey: string;
    /// <summary>Name in TAtlasPluginSettings.Load/Save.</summary>
    NewName: string;
    /// <summary>Schlüssel (x-key) der Einstellung.</summary>
    NewKey: string;
    Outcome: TAtlasSettingsRenameOutcome;
    /// <summary>Eine Zeile für das Protokoll, z. B. „Einstellung welcomePage.issues.query heißt jetzt
    /// issues.query“.</summary>
    function LogLine: string;
  end;

  TAtlasSettingsRenames = class
  public
    /// <summary>Frühere Namen aller Plugin-Einträge in ACatalog nach x-renamedFrom übernehmen: AStore liest und
    /// schreibt die Werte, ANames prüft und entfernt die Namen (meist dasselbe Objekt). Liefert je gefundenem
    /// früheren Namen ein Ergebnis; leer, wenn nichts zu tun war.</summary>
    class function Apply(const AStore: IAtlasSettingsStore; const ANames: IAtlasSettingsNames;
      ACatalog: TAtlasSettingsCatalog): TArray<TAtlasSettingsRename>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit.</summary>
  TRenameText = (Moved, Superseded, WrongKind);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TRenameText] of string = (
    (
     'Einstellung %s heißt jetzt %s; Wert übernommen',
     'Warnung: Einstellung %s stand zusätzlich unter dem früheren Namen %s; es gilt der neue Wert, der alte wurde entfernt',
     'Warnung: Einstellung %s (früher %s) hatte einen Wert der falschen Art; er wurde entfernt'),
    (
     'Setting %s is now called %s; value taken over',
     'Warning: setting %s was also stored under the former name %s; the new value applies, the old one was removed',
     'Warning: setting %s (formerly %s) had a value of the wrong kind; it was removed'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TRenameText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

// Wert unter AName in der Art von AKind lesen; False, wenn dort ein Wert anderer Art steht. Zwei Lesungen mit
// verschiedener Vorgabe unterscheiden „Wert gleich Vorgabe“ von „Wert nicht lesbar“.
function ReadValue(const AStore: IAtlasSettingsStore; AKind: TAtlasSettingKind; const AName: string;
  out ANumber: Integer; out AText: string): Boolean;
begin
  ANumber := 0;
  AText := '';
  if AKind in [akBoolean, akInteger] then
  begin
    ANumber := AStore.ReadInteger(AName, 0);
    Result := (ANumber <> 0) or (AStore.ReadInteger(AName, 1) = 0);
  end
  else
  begin
    AText := AStore.ReadString(AName, '');
    Result := (AText <> '') or (AStore.ReadString(AName, #1) = '');
  end;
end;

{ TAtlasSettingsRename }

function TAtlasSettingsRename.LogLine: string;
begin
  case Outcome of
    srMoved:
      Result := Format(UiText(TRenameText.Moved), [OldKey, NewKey]);
    srSuperseded:
      Result := Format(UiText(TRenameText.Superseded), [NewKey, OldKey]);
  else
    Result := Format(UiText(TRenameText.WrongKind), [NewKey, OldKey]);
  end;
end;

/// <summary>Wert von AFormer unter dem neuen Namen speichern; False bei einem Wert der falschen Art.</summary>
function MoveValue(const AStore: IAtlasSettingsStore; const AEntry: TAtlasCatalogEntry;
  const AFormer: string): Boolean;
var
  mNumber: Integer;
  mText: string;
begin
  Result := ReadValue(AStore, AEntry.Kind, AFormer, mNumber, mText);
  if not Result then
  begin
    Exit;
  end;
  if AEntry.Kind in [akBoolean, akInteger] then
  begin
    AStore.WriteInteger(AEntry.Name, mNumber);
  end
  else
  begin
    AStore.WriteString(AEntry.Name, mText);
  end;
end;

/// <summary>Früheren Namen AFormer von AEntry übernehmen und entfernen.</summary>
function RenameOne(const AStore: IAtlasSettingsStore; const ANames: IAtlasSettingsNames;
  const AEntry: TAtlasCatalogEntry; const AFormer: string): TAtlasSettingsRename;
begin
  Result := Default(TAtlasSettingsRename);
  Result.OldName := AFormer;
  Result.OldKey := AFormer;
  if Length(AEntry.FormerKeys) > 0 then
  begin
    Result.OldKey := AEntry.FormerKeys[0];
  end;
  Result.NewName := AEntry.Name;
  Result.NewKey := AEntry.Key;
  if ANames.Contains(AEntry.Name) then
  begin
    Result.Outcome := srSuperseded;
  end
  else if MoveValue(AStore, AEntry, AFormer) then
  begin
    Result.Outcome := srMoved;
  end
  else
  begin
    Result.Outcome := srInvalid;
  end;
  ANames.Remove(AFormer);
end;

{ TAtlasSettingsRenames }

class function TAtlasSettingsRenames.Apply(const AStore: IAtlasSettingsStore; const ANames: IAtlasSettingsNames;
  ACatalog: TAtlasSettingsCatalog): TArray<TAtlasSettingsRename>;
var
  mIndex: Integer;
  mEntry: TAtlasCatalogEntry;
  mFormer: string;
begin
  Result := nil;
  for mIndex := 0 to ACatalog.Count - 1 do
  begin
    mEntry := ACatalog[mIndex];
    if mEntry.Source <> asPlugin then
    begin
      Continue;
    end;
    for mFormer in mEntry.RenamedFrom do
    begin
      if not SameText(mFormer, mEntry.Name) and ANames.Contains(mFormer) then
      begin
        Result := Result + [RenameOne(AStore, ANames, mEntry, mFormer)];
      end;
    end;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Settings.Renames', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
