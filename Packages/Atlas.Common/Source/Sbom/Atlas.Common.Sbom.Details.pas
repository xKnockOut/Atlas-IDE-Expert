/// <summary>Ermittelt Version, Lizenz und weitere Angaben der Bibliotheken einer Stückliste (#3614) aus atlas.json,
/// Lizenzdateien und Paketbeschreibungen.</summary>
/// <remarks>
/// Version, Lizenz und weitere Angaben der Bibliotheken der Stückliste (#3614). Je Bibliothekswurzel gilt, erster
/// Treffer gewinnt:
///
///   1. Eintrag aus sbom.components in atlas.json, dessen Maske auf den Ordner passt (Projekt vor global; was der
///      Eintrag nicht nennt, bleibt der Erkennung)
///   2. Lizenz: Datei LICENSE*, LICENCE* oder COPYING* im Ordner, Text gegen die SPDX-Lizenzen
///      (TLicenseTextMatch); mehrere Dateien mit verschiedenen Lizenzen ergeben nur dann "A OR B", wenn eine README
///      es so schreibt, sonst keine Kennung und einen Hinweis
///   3. Version: Git-Tag genau am ausgecheckten Stand, sonst der Commit (ISbomRepository); ohne Arbeitskopie keine
///      Version. Geraten wird nie.
///
/// Die Erkennung liest nur den Ordner der Bibliothek und startet je Bibliothek höchstens die Abfrage der Version.
/// Hinweise (TSbomNotes) sagen, was fehlt und woher eine Angabe kommt.</remarks>
unit Atlas.Common.Sbom.Details;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Was die Erkennung zu einer Bibliothek findet, ohne die Einträge aus atlas.json.</summary>
  TSbomDetected = record
    /// <summary>Git-Tag oder Commit; '' ohne Arbeitskopie.</summary>
    Version: string;
    /// <summary>TSbomNotes.cVersionFromTag oder cVersionFromCommit; '' ohne Version.</summary>
    VersionNote: string;
    /// <summary>SPDX-Ausdruck der Lizenz; '' ohne Lizenzdatei, bei unbekanntem Text und bei mehreren Lizenzen.
    /// </summary>
    License: string;
    /// <summary>Dateiname (ohne Pfad), aus dem die Lizenz kommt, sonst der der ersten Lizenzdatei; '' ohne.</summary>
    LicenseFile: string;
    /// <summary>Hinweise zur Lizenz: Dateien, die keiner Lizenz entsprechen, und Streit zwischen mehreren.</summary>
    LicenseNotes: TArray<string>;
  end;

  TSbomDetails = class
  public
    /// <summary>Erkennt Version und Lizenz der Bibliothek in AFolder. AFiles und ARepository dürfen nil sein
    /// (dann gibt es dazu nichts).</summary>
    class function Detect(const AFolder: string; AFiles: ISbomFiles; ARepository: ISbomRepository): TSbomDetected;
      static;
    /// <summary>Der erste Eintrag aus ASettings, dessen Maske auf den Ordner AFolder passt.</summary>
    class function SettingFor(const AFolder: string; const ASettings: TArray<TSbomComponentSetting>;
      out ASetting: TSbomComponentSetting): Boolean; static;
    /// <summary>Trägt die Angaben in AComponent ein: erst den Eintrag ASetting (wenn AHasSetting), für den Rest die
    /// Erkennung ADetected; Hinweise "unbekannt" entfallen, wo es eine Angabe gibt.</summary>
    class procedure Fill(var AComponent: TSbomComponent; const ADetected: TSbomDetected; AHasSetting: Boolean;
      const ASetting: TSbomComponentSetting); static;
    /// <summary>Erkennt und ergänzt eine Bibliothek (Detect, SettingFor, Fill); liefert die Erkennung.</summary>
    class function Complete(var AComponent: TSbomComponent; const AInputs: TSbomInputs): TSbomDetected; static;
    /// <summary>Ergänzt alle Bibliotheken (Art Library_) in AComponents; Komponenten der Installation (ohne
    /// Ordner) nur aus einem Eintrag, dessen "match" genau ihr Name ist (DUnitX, Indy …, #3894); Masken wie "**"
    /// treffen sie nicht.</summary>
    class procedure Apply(var AComponents: TArray<TSbomComponent>; const AInputs: TSbomInputs); static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Common.Licenses.TextMatch,
  Atlas.Common.Projects.Paths;

const
  cLicenseMasks: array[0..2] of string = ('LICENSE*', 'LICENCE*', 'COPYING*');
  cReadmeMask = 'README*';
  /// <summary>Mehr Lizenzdateien liest die Erkennung nicht (Ordner mit Textsammlungen).</summary>
  cMaxLicenseFiles = 6;
  cMaxReadmes = 3;

type
  /// <summary>Eine Lizenzdatei mit dem Ergebnis des Textabgleichs.</summary>
  TLicenseFile = record
    Name: string;
    FileName: string;
    /// <summary>'' = keiner bekannten Lizenz entsprechend oder nicht lesbar.</summary>
    Id: string;
  end;

function NameOf(const AFileName: string): string;
begin
  Result := Copy(AFileName, LastDelimiter('\/', AFileName) + 1, MaxInt);
end;

procedure AddNote(var AComponent: TSbomComponent; const ANote: string);
begin
  AComponent.Notes := AComponent.Notes + [ANote];
end;

procedure RemoveNote(var AComponent: TSbomComponent; const ANote: string);
var
  mNote: string;
  mKept: TArray<string>;
begin
  mKept := nil;
  for mNote in AComponent.Notes do
  begin
    if mNote <> ANote then
    begin
      mKept := mKept + [mNote];
    end;
  end;
  AComponent.Notes := mKept;
end;

{ Version }

procedure DetectVersion(const AFolder: string; ARepository: ISbomRepository; var ADetected: TSbomDetected);
var
  mState: TSbomRepositoryState;
begin
  if (ARepository = nil) or not ARepository.StateOf(AFolder, mState) then
  begin
    Exit;
  end;
  if mState.Tag <> '' then
  begin
    ADetected.Version := mState.Tag;
    ADetected.VersionNote := TSbomNotes.cVersionFromTag;
  end
  else if mState.Commit <> '' then
  begin
    ADetected.Version := mState.Commit;
    ADetected.VersionNote := TSbomNotes.cVersionFromCommit;
  end;
end;

{ Lizenz }

/// <summary>Lizenzdateien des Ordners, nach Namen sortiert, ohne Doppelte (die Masken überschneiden sich nie, aber
/// die Betriebssysteme unterscheiden Groß- und Kleinschreibung verschieden).</summary>
function LicenseFilesOf(AFiles: ISbomFiles; const AFolder: string): TArray<string>;
var
  mMask, mFile: string;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMask in cLicenseMasks do
    begin
      for mFile in AFiles.ListFiles(AFolder, mMask) do
      begin
        if not mSeen.ContainsKey(TPathKeys.KeyOf(mFile)) then
        begin
          mSeen.Add(TPathKeys.KeyOf(mFile), True);
          Result := Result + [mFile];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(NameOf(ALeft), NameOf(ARight));
    end));
  if Length(Result) > cMaxLicenseFiles then
  begin
    SetLength(Result, cMaxLicenseFiles);
  end;
end;

function IdentifyFiles(AFiles: ISbomFiles; const AFileNames: TArray<string>): TArray<TLicenseFile>;
var
  mFileName, mText: string;
  mFound: TLicenseFile;
begin
  Result := nil;
  for mFileName in AFileNames do
  begin
    mFound := Default(TLicenseFile);
    mFound.FileName := mFileName;
    mFound.Name := NameOf(mFileName);
    if AFiles.ReadText(mFileName, mText) then
    begin
      TLicenseTextMatch.Identify(mText, mFound.Id);
    end;
    Result := Result + [mFound];
  end;
end;

/// <summary>Kennungen der erkannten Dateien in der Reihenfolge ihres ersten Auftretens, ohne Doppelte.</summary>
function DistinctIds(const AFound: TArray<TLicenseFile>): TArray<string>;
var
  mFound: TLicenseFile;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mFound in AFound do
    begin
      if (mFound.Id <> '') and not mSeen.ContainsKey(mFound.Id) then
      begin
        mSeen.Add(mFound.Id, True);
        Result := Result + [mFound.Id];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function NamesWithoutId(const AFound: TArray<TLicenseFile>): string;
var
  mFound: TLicenseFile;
begin
  Result := '';
  for mFound in AFound do
  begin
    if mFound.Id = '' then
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + mFound.Name;
    end;
  end;
end;

function NamesWithId(const AFound: TArray<TLicenseFile>): string;
var
  mFound: TLicenseFile;
begin
  Result := '';
  for mFound in AFound do
  begin
    if mFound.Id <> '' then
    begin
      if Result <> '' then
      begin
        Result := Result + '; ';
      end;
      Result := Result + mFound.Name + ': ' + mFound.Id;
    end;
  end;
end;

function FileOfId(const AFound: TArray<TLicenseFile>; const AId: string): string;
var
  mFound: TLicenseFile;
begin
  for mFound in AFound do
  begin
    if mFound.Id = AId then
    begin
      Exit(mFound.Name);
    end;
  end;
  Result := '';
end;

/// <summary>Kennung ohne Zusatz "-only", kleingeschrieben: so schreibt eine README sie meist.</summary>
function ShortId(const AId: string): string;
begin
  Result := LowerCase(StringReplace(AId, '-only', '', [rfReplaceAll, rfIgnoreCase]));
end;

/// <summary>Sagt eine README des Ordners, dass AFirst oder ASecond gilt ("MPL-1.1 OR LGPL-2.1")?</summary>
function ReadmeSaysEither(AFiles: ISbomFiles; const AFolder, AFirst, ASecond: string): Boolean;
var
  mFileName, mText: string;
  mFirst, mSecond: string;
  mCount: Integer;
begin
  mFirst := ShortId(AFirst);
  mSecond := ShortId(ASecond);
  mCount := 0;
  for mFileName in AFiles.ListFiles(AFolder, cReadmeMask) do
  begin
    Inc(mCount);
    if (mCount > cMaxReadmes) then
    begin
      Break;
    end;
    if AFiles.ReadText(mFileName, mText) then
    begin
      mText := ShortId(mText);
      if mText.Contains(mFirst + ' or ' + mSecond) or mText.Contains(mSecond + ' or ' + mFirst) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

procedure DecideLicense(AFiles: ISbomFiles; const AFolder: string; const AFound: TArray<TLicenseFile>;
  var ADetected: TSbomDetected);
var
  mIds: TArray<string>;
begin
  mIds := DistinctIds(AFound);
  ADetected.LicenseFile := AFound[0].Name;
  if NamesWithoutId(AFound) <> '' then
  begin
    ADetected.LicenseNotes := ADetected.LicenseNotes + [Format(TSbomNotes.cLicenseNotRecognised,
      [NamesWithoutId(AFound)])];
  end;
  if Length(mIds) = 1 then
  begin
    ADetected.License := mIds[0];
    ADetected.LicenseFile := FileOfId(AFound, mIds[0]);
  end
  else if (Length(mIds) = 2) and ReadmeSaysEither(AFiles, AFolder, mIds[0], mIds[1]) then
  begin
    ADetected.License := mIds[0] + ' OR ' + mIds[1];
    ADetected.LicenseFile := FileOfId(AFound, mIds[0]);
  end
  else if Length(mIds) >= 2 then
  begin
    ADetected.LicenseNotes := ADetected.LicenseNotes + [Format(TSbomNotes.cSeveralLicenses, [NamesWithId(AFound)])];
  end;
end;

procedure DetectLicense(const AFolder: string; AFiles: ISbomFiles; var ADetected: TSbomDetected);
var
  mFound: TArray<TLicenseFile>;
begin
  if AFiles = nil then
  begin
    Exit;
  end;
  mFound := IdentifyFiles(AFiles, LicenseFilesOf(AFiles, AFolder));
  if Length(mFound) > 0 then
  begin
    DecideLicense(AFiles, AFolder, mFound, ADetected);
  end;
end;

{ Eintrag aus sbom.components }

procedure ApplySetting(var AComponent: TSbomComponent; const ASetting: TSbomComponentSetting);
begin
  if ASetting.Name <> '' then
  begin
    AComponent.Name := ASetting.Name;
  end;
  if ASetting.Version <> '' then
  begin
    AComponent.Version := ASetting.Version;
  end;
  if ASetting.License <> '' then
  begin
    AComponent.LicenseId := ASetting.License;
    AComponent.LicenseName := '';
  end;
  if ASetting.Supplier <> '' then
  begin
    AComponent.Supplier := ASetting.Supplier;
  end;
  if ASetting.Purl <> '' then
  begin
    AComponent.Purl := ASetting.Purl;
  end;
  AddNote(AComponent, TSbomNotes.cFromSettings);
end;

procedure ApplyDetected(var AComponent: TSbomComponent; const ADetected: TSbomDetected);
var
  mNote: string;
begin
  if (AComponent.Version = '') and (ADetected.Version <> '') then
  begin
    AComponent.Version := ADetected.Version;
    AddNote(AComponent, ADetected.VersionNote);
  end;
  if (AComponent.LicenseId <> '') or (AComponent.LicenseName <> '') then
  begin
    Exit;
  end;
  if ADetected.License <> '' then
  begin
    AComponent.LicenseId := ADetected.License;
    AddNote(AComponent, Format(TSbomNotes.cLicenseFromFile, [ADetected.LicenseFile]));
  end;
  for mNote in ADetected.LicenseNotes do
  begin
    AddNote(AComponent, mNote);
  end;
end;

/// <summary>Der erste Eintrag aus ASettings, dessen "match" genau AName ist (ohne Groß-/Kleinschreibung).</summary>
function SettingForName(const AName: string; const ASettings: TArray<TSbomComponentSetting>;
  out ASetting: TSbomComponentSetting): Boolean;
var
  mEntry: TSbomComponentSetting;
begin
  ASetting := Default(TSbomComponentSetting);
  for mEntry in ASettings do
  begin
    if SameText(Trim(mEntry.Match), AName) then
    begin
      ASetting := mEntry;
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TSbomDetails }

class function TSbomDetails.Detect(const AFolder: string; AFiles: ISbomFiles;
  ARepository: ISbomRepository): TSbomDetected;
begin
  Result := Default(TSbomDetected);
  DetectVersion(AFolder, ARepository, Result);
  DetectLicense(AFolder, AFiles, Result);
end;

class function TSbomDetails.SettingFor(const AFolder: string; const ASettings: TArray<TSbomComponentSetting>;
  out ASetting: TSbomComponentSetting): Boolean;
var
  mFolder: string;
  mEntry: TSbomComponentSetting;
begin
  ASetting := Default(TSbomComponentSetting);
  mFolder := TProjectPaths.Normalize(AFolder);
  while (mFolder <> '') and CharInSet(mFolder[Length(mFolder)], ['\', '/']) do
  begin
    Delete(mFolder, Length(mFolder), 1);
  end;
  for mEntry in ASettings do
  begin
    // Mit Trenner am Ende trifft auch "…\SynEdit\**" den Ordner selbst, ohne ihn "C:\Libs\*".
    if MatchesGlob(mEntry.Match, mFolder) or MatchesGlob(mEntry.Match, mFolder + '\') then
    begin
      ASetting := mEntry;
      Exit(True);
    end;
  end;
  Result := False;
end;

class procedure TSbomDetails.Fill(var AComponent: TSbomComponent; const ADetected: TSbomDetected;
  AHasSetting: Boolean; const ASetting: TSbomComponentSetting);
begin
  if AHasSetting then
  begin
    ApplySetting(AComponent, ASetting);
  end;
  ApplyDetected(AComponent, ADetected);
  if AComponent.Version <> '' then
  begin
    RemoveNote(AComponent, TSbomNotes.cVersionUnknown);
  end;
  if (AComponent.LicenseId <> '') or (AComponent.LicenseName <> '') then
  begin
    RemoveNote(AComponent, TSbomNotes.cLicenseUnknown);
  end;
end;

class function TSbomDetails.Complete(var AComponent: TSbomComponent; const AInputs: TSbomInputs): TSbomDetected;
var
  mSetting: TSbomComponentSetting;
  mHasSetting: Boolean;
begin
  Result := Detect(AComponent.Folder, AInputs.Files, AInputs.Repository);
  mHasSetting := SettingFor(AComponent.Folder, AInputs.Settings, mSetting);
  Fill(AComponent, Result, mHasSetting, mSetting);
end;

class procedure TSbomDetails.Apply(var AComponents: TArray<TSbomComponent>; const AInputs: TSbomInputs);
var
  mIndex: Integer;
  mSetting: TSbomComponentSetting;
begin
  for mIndex := 0 to High(AComponents) do
  begin
    if (AComponents[mIndex].Kind = TSbomComponentKind.Library_) and (AComponents[mIndex].Folder <> '') then
    begin
      Complete(AComponents[mIndex], AInputs);
    end
    else if (AComponents[mIndex].Kind = TSbomComponentKind.Installation) and
      SettingForName(AComponents[mIndex].Name, AInputs.Settings, mSetting) then
    begin
      Fill(AComponents[mIndex], Default(TSbomDetected), True, mSetting);
    end;
  end;
end;

end.
