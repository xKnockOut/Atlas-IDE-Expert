/// <summary>Welche Dateien der lokale Verlauf festhält: unter dem Ordner, nicht ausgeschlossen, Text.</summary>
/// <remarks>
/// Auswahl der Dateien des lokalen Verlaufs (#4005):
/// - Nur Dateien unter dem Ordner des Verlaufs; draußen bleiben die Verwaltungsdaten der Versionsverwaltung, __history
///   und __recovery der IDE, die Ausgabe- und DCU-Ordner und was auf eine Maske aus vcs.localHistory.exclude passt.
/// - Eine Maske ohne Schrägstrich gilt in jedem Unterordner, wie in .gitignore; mit Schrägstrich gilt sie ab dem Ordner
///   des Verlaufs (Atlas.Text.Glob).
/// - Ein Ausgabeordner, der den ganzen Verlauf umfasst (Ausgabe neben der Projektdatei), zählt nicht: Sonst hielte der
///   Verlauf nichts fest.
/// - Ob eine Datei Text ist, entscheidet ihr Inhalt, nicht die Endung.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>Auswahl der Dateien eines Ordners. Nach dem Anlegen unveränderlich.</summary>
  TAtlasLocalHistoryFilter = class
  public const
    /// <summary>Größere Dateien hält der Verlauf nicht fest.</summary>
    cMaxFileBytes = 8 * 1024 * 1024;
  private
    /// <summary>Wurzel, normalisiert und ohne Trenner am Ende.</summary>
    FRoot: string;
    /// <summary>Masken bezogen auf die Wurzel.</summary>
    FMasks: TArray<string>;
    /// <summary>Ausgabeordner, normalisiert, mit "/" am Ende.</summary>
    FOutputs: TArray<string>;
    /// <summary>APath normalisiert und ohne Trenner am Ende.</summary>
    class function Folder(const APath: string): string; static;
    /// <summary>Nimmt die Masken AExclude auf; eine ohne Schrägstrich gilt in jedem Unterordner.</summary>
    procedure AddMasks(const AExclude: TArray<string>);
    /// <summary>Nimmt die Ausgabeordner AFolders auf, außer sie umfassen die Wurzel.</summary>
    procedure AddOutputs(const AFolders: TArray<string>);
    /// <summary>Liegt ARelative in einem Ordner, der nie zum Verlauf gehört?</summary>
    class function IsAdministration(const ARelative: string): Boolean; static;
    /// <summary>Passt ARelative auf eine der Masken?</summary>
    function IsMasked(const ARelative: string): Boolean;
    /// <summary>Liegt APath (normalisiert) in einem Ausgabeordner?</summary>
    function IsOutput(const APath: string): Boolean;
  public
    /// <summary>Auswahl für den Ordner ARoot nach ARules.</summary>
    constructor Create(const ARoot: string; const ARules: TAtlasLocalHistoryRules);
    /// <summary>Gehört AFileName (voller Pfad) nach Ort und Namen zum Verlauf?</summary>
    function Accepts(const AFileName: string): Boolean;
    /// <summary>Schließt eine Maske die Datei AFileName (voller Pfad) aus? Ausgabeordner zählen nicht: Sie wechseln mit
    /// der Konfiguration.</summary>
    function IsExcluded(const AFileName: string): Boolean;
    /// <summary>Formulare, die zur Unit AFileName gehören können (.dfm, .fmx), auch wenn es sie nicht gibt; leer für
    /// andere Dateien.</summary>
    class function FormsOf(const AFileName: string): TArray<string>; static;
    /// <summary>Ist ABytes Text? Nicht bei einem Nullbyte (außer in UTF-16 mit BOM) und nicht bei einem binär
    /// gespeicherten Formular.</summary>
    class function IsText(const ABytes: TBytes): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Encoding,
  Atlas.Text.Glob,
  Atlas.Text.Names;

const
  /// <summary>Ordner (in einem Worktree auch Dateien), die nie zum Verlauf gehören.</summary>
  cAdministration: array[0..5] of string = ('.git', '.svn', '.hg', '__history', '__recovery', '..');
  /// <summary>Beliebig viele Ordner in einer Maske.</summary>
  cAnyFolders = '**/';

{ TAtlasLocalHistoryFilter }

constructor TAtlasLocalHistoryFilter.Create(const ARoot: string; const ARules: TAtlasLocalHistoryRules);
begin
  inherited Create;
  FRoot := Folder(ARoot);
  AddMasks(ARules.Exclude);
  AddOutputs(ARules.OutputFolders);
end;

class function TAtlasLocalHistoryFilter.Folder(const APath: string): string;
begin
  Result := TTextGlob.Normalize(APath);
  while Result.EndsWith('/') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

procedure TAtlasLocalHistoryFilter.AddMasks(const AExclude: TArray<string>);
var
  mMask, mText: string;
begin
  for mMask in AExclude do
  begin
    mText := Trim(mMask).Replace('\', '/');
    if mText.Contains('/') then
    begin
      FMasks := FMasks + [mText];
    end
    else if mText <> '' then
    begin
      // Ein Name ohne Platzhalter kann auch ein Ordner sein: dann alles darunter.
      FMasks := FMasks + [cAnyFolders + mText, cAnyFolders + mText + '/**'];
    end;
  end;
end;

procedure TAtlasLocalHistoryFilter.AddOutputs(const AFolders: TArray<string>);
var
  mFolder, mPath: string;
begin
  for mFolder in AFolders do
  begin
    mPath := Folder(mFolder) + '/';
    if not (FRoot + '/').StartsWith(mPath) then
    begin
      FOutputs := FOutputs + [mPath];
    end;
  end;
end;

class function TAtlasLocalHistoryFilter.IsAdministration(const ARelative: string): Boolean;
var
  mPart: string;
begin
  Result := False;
  for mPart in ARelative.Split(['/']) do
  begin
    Result := Result or MatchText(mPart, cAdministration);
  end;
end;

function TAtlasLocalHistoryFilter.IsMasked(const ARelative: string): Boolean;
var
  mMask: string;
begin
  Result := False;
  for mMask in FMasks do
  begin
    Result := Result or TTextGlob.Matches(mMask, ARelative);
  end;
end;

function TAtlasLocalHistoryFilter.IsOutput(const APath: string): Boolean;
var
  mFolder: string;
begin
  Result := False;
  for mFolder in FOutputs do
  begin
    Result := Result or APath.StartsWith(mFolder);
  end;
end;

function TAtlasLocalHistoryFilter.Accepts(const AFileName: string): Boolean;
var
  mPath, mRelative: string;
begin
  mPath := TTextGlob.Normalize(AFileName);
  Result := mPath.StartsWith(FRoot + '/');
  if Result then
  begin
    mRelative := mPath.Substring(Length(FRoot) + 1);
    Result := (mRelative <> '') and not IsAdministration(mRelative) and not IsOutput(mPath) and
      not IsMasked(mRelative);
  end;
end;

function TAtlasLocalHistoryFilter.IsExcluded(const AFileName: string): Boolean;
var
  mPath: string;
begin
  mPath := TTextGlob.Normalize(AFileName);
  Result := mPath.StartsWith(FRoot + '/') and IsMasked(mPath.Substring(Length(FRoot) + 1));
end;

class function TAtlasLocalHistoryFilter.FormsOf(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if TTextNames.UnitNameOf(AFileName) <> '' then
  begin
    Result := TArray<string>.Create(ChangeFileExt(AFileName, '.dfm'), ChangeFileExt(AFileName, '.fmx'));
  end;
end;

class function TAtlasLocalHistoryFilter.IsText(const ABytes: TBytes): Boolean;
var
  mByte: Byte;
begin
  Result := not TTextEncodingProbe.IsBinaryForm(ABytes);
  if not Result or (TTextEncodingProbe.BomOf(ABytes) in [TTextBom.Utf16LE, TTextBom.Utf16BE]) then
  begin
    Exit;
  end;
  for mByte in ABytes do
  begin
    if mByte = 0 then
    begin
      Exit(False);
    end;
  end;
end;

end.
