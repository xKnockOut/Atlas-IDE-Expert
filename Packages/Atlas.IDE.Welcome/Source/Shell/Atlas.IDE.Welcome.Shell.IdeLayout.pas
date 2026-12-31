/// <summary>Layout der Willkommensseite der IDE: Atlas oben einsetzen, Sicherung zurückschreiben, Atlas
/// entfernen.</summary>
/// <remarks>
/// Layout der Willkommensseite der IDE (#753, #761, #1114) für die Steuerung
/// (Atlas.IDE.Welcome.Shell.Commands):
/// - Place sichert den Registry-Schlüssel WelcomePage der IDE nach
///   %LOCALAPPDATA%\Atlas\welcomepage-layout-backup.json (nur, wenn noch keine
///   Sicherung existiert) und setzt „Atlas“ oben über alle Spalten.
///   Unplace schreibt die Sicherung exakt zurück.
/// - Retire nimmt Atlas von der Willkommensseite der IDE: Gibt es die
///   Sicherung, schreibt es sie zurück und löscht sie; sonst nimmt es seine
///   Kennungen aus dem Schlüssel.
/// - Hält die IDE ihr Layout im Speicher und schreibt es beim Beenden zurück,
///   wiederholt CheckPending beim nächsten Start den gewünschten Stand (Marke
///   …-pending: "atlas" oder der Schlüssel als JSON).
/// Abgeteilt aus Atlas.IDE.Welcome.Shell.Commands (Atlas-Befunde).</remarks>
unit Atlas.IDE.Welcome.Shell.IdeLayout;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Foundation.Registry;

type
  TAtlasIdeWelcomeIdeLayout = class
  private
    FAccess: IAtlasRegistryAccess;
    FMessage: TProc<string>;
    /// <summary>Registry-Schlüssel WelcomePage der IDE.</summary>
    class function WelcomeKey: string; static;
    /// <summary>Steht der Bereich „Atlas“ oben über alle Spalten?</summary>
    function BoardPlaced: Boolean;
    /// <summary>Setzt den Bereich „Atlas“ oben über alle Spalten; ohne Raster ausgehend von der Vorgabe der
    /// IDE.</summary>
    function PlaceBoard: Boolean;
  public
    /// <summary>AAccess: Registry der IDE (aus der Composition); AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const AAccess: IAtlasRegistryAccess; const AMessage: TProc<string>);
    /// <summary>Basisschlüssel der laufenden IDE ohne führenden Backslash (z. B. Software\Embarcadero\BDS\37.0).
    /// </summary>
    class function IdeBaseKey: string; static;
    /// <summary>Sollen nach den Einstellungen Atlas-Bereiche auf der Willkommensseite der IDE stehen?</summary>
    class function Wanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Gewünschten Stand aus der Marke wiederholen, falls die IDE ihn beim Beenden überschrieben hat.
    /// </summary>
    procedure CheckPending;
    /// <summary>Atlas-Bereiche von der Willkommensseite der IDE nehmen; meldet sich nur, wenn es etwas zu tun gab.
    /// </summary>
    procedure Retire;
    /// <summary>Marke des gewünschten Stands löschen.</summary>
    procedure ClearPending;
    /// <summary>Sichern und „Atlas“ oben platzieren; False, wenn es keine Willkommensseite gibt oder die Sicherung
    /// scheitert. AReport: Erfolg melden.</summary>
    function Place(AReport: Boolean): Boolean;
    /// <summary>Gesicherten Stand zurückschreiben; False ohne Sicherung (mit AReport gemeldet).</summary>
    function Unplace(AReport: Boolean): Boolean;
    /// <summary>Wird für Tests ersetzt.</summary>
    property Access: IAtlasRegistryAccess read FAccess write FAccess;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Page.Hosting.IdePage,
  ToolsAPI,
  Atlas.Text.AppData,
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Core.RegistryBackup;

function AtlasFolder: string;
begin
  Result := TPath.Combine(TAppData.Local, 'Atlas');
end;

function PendingFile: string;
begin
  Result := TPath.Combine(AtlasFolder, 'welcomepage-layout-pending');
end;

/// <summary>Textdatei lesen, mit oder ohne Byte-Order-Mark (frühere Fassungen schrieben eines); teilt Löschen,
/// damit es das atomare Ersetzen nicht blockiert. EInOutError, wenn sie nicht lesbar ist.</summary>
function ReadText(const AFileName: string): string;
const
  cNotReadable = 'Datei der Willkommensseite nicht lesbar';
begin
  if not TAtlasDataFile.TryRead(AFileName, Result) then
  begin
    raise EInOutError.Create(cNotReadable);
  end;
end;

function BoardId: string;
begin
  Result := TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cBoard);
end;

{ TAtlasIdeWelcomeIdeLayout }

constructor TAtlasIdeWelcomeIdeLayout.Create(const AAccess: IAtlasRegistryAccess; const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := AMessage;
  FAccess := AAccess;
end;

class function TAtlasIdeWelcomeIdeLayout.IdeBaseKey: string;
var
  mServices: IOTAServices;
begin
  Result := '';
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := mServices.GetBaseRegistryKey;
  end;
  while (Result <> '') and (Result[1] = '\') do
  begin
    Delete(Result, 1, 1);
  end;
end;

class function TAtlasIdeWelcomeIdeLayout.WelcomeKey: string;
begin
  Result := TAtlasWelcomeBackup.WelcomeKey(IdeBaseKey);
end;

function TAtlasIdeWelcomeIdeLayout.BoardPlaced: Boolean;
var
  mKey: TAtlasRegKey;
  mLayout: TAtlasHostLayout;
begin
  mKey := TAtlasRegistryKeys.Read(FAccess, WelcomeKey);
  try
    Result := (mKey <> nil) and TAtlasHostLayout.Read(mKey, mLayout) and
      mLayout.HasAtlasOnTop(BoardId, TAtlasWelcomeIds.cPluginPrefix);
  finally
    mKey.Free;
  end;
end;

function TAtlasIdeWelcomeIdeLayout.PlaceBoard: Boolean;
var
  mKey: TAtlasRegKey;
  mLayout: TAtlasHostLayout;
begin
  mKey := TAtlasRegistryKeys.Read(FAccess, WelcomeKey);
  try
    if mKey = nil then
    begin
      mKey := TAtlasRegKey.Create('WelcomePage');
    end;
    // Ohne Raster in der Registry zeigt die IDE ihre Vorgabe; von der gehen wir aus.
    if not TAtlasHostLayout.Read(mKey, mLayout) then
    begin
      mLayout := TAtlasHostLayout.IdeDefault;
    end;
    Result := not mLayout.HasAtlasOnTop(BoardId, TAtlasWelcomeIds.cPluginPrefix);
    if Result then
    begin
      mLayout.WithAtlasOnTop(BoardId, TAtlasWelcomeIds.cPluginPrefix).WriteTo(mKey);
      TAtlasRegistryKeys.Replace(FAccess, WelcomeKey, mKey);
    end;
  finally
    mKey.Free;
  end;
end;

class function TAtlasIdeWelcomeIdeLayout.Wanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.WelcomePage and TAtlasWelcomeSettings.From(ASettings).WelcomePageIdePage;
end;

procedure TAtlasIdeWelcomeIdeLayout.CheckPending;
begin
  // Die Marke enthält den gewünschten Stand: "atlas" oder den Schlüssel WelcomePage, der gelten soll. Hat die
  // IDE ihr Layout beim Beenden aus dem Speicher zurückgeschrieben, wird der Stand hier wiederholt; gilt er beim
  // Start schon, hat die IDE ihn übernommen und die Marke entfällt.
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mWanted: string;
      mCurrent: TAtlasPluginSettings;
      mDone: Boolean;
    begin
      if not FileExists(PendingFile) then
      begin
        Exit;
      end;
      mWanted := Trim(ReadText(PendingFile));
      mCurrent := TAtlasSettings.Current;
      if mWanted = 'atlas' then
      begin
        mDone := not Wanted(mCurrent) or
          not SameText(TAtlasWelcomeSettings.From(mCurrent).WelcomePageLayout, 'atlas') or BoardPlaced;
        if not mDone then
        begin
          PlaceBoard;
        end;
      end
      else
      begin
        mDone := TAtlasWelcomeBackup.Matches(FAccess, mWanted) or not TAtlasWelcomeBackup.Restore(FAccess, mWanted);
      end;
      if mDone then
      begin
        ClearPending;
      end;
    end);
end;

procedure TAtlasIdeWelcomeIdeLayout.Retire;
begin
  // Danach ist die Sicherung verbraucht: „Atlas-Layout anwenden“ sichert beim nächsten Mal neu.
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mBackup, mSaved, mSnapshot: string;
      mOutcome: TAtlasRetireResult;
    begin
      mBackup := TAtlasWelcomeBackup.BackupFile(AtlasFolder);
      mSaved := '';
      if FileExists(mBackup) then
      begin
        mSaved := ReadText(mBackup);
      end;
      mOutcome := TAtlasWelcomeRetire.Run(FAccess, WelcomeKey, mSaved, TAtlasWelcomeIds.cPluginPrefix, mSnapshot);
      // Die Sicherung hat ausgedient, auch wenn sie nicht mehr lesbar war.
      if FileExists(mBackup) then
      begin
        System.SysUtils.DeleteFile(mBackup);
      end;
      if mOutcome = TAtlasRetireResult.Nothing then
      begin
        Exit;
      end;
      TAtlasDataFile.Write(PendingFile, mSnapshot);
      if Assigned(FMessage) then
      begin
        FMessage(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeRetired));
      end;
    end);
end;

procedure TAtlasIdeWelcomeIdeLayout.ClearPending;
begin
  System.SysUtils.DeleteFile(PendingFile);
end;

function TAtlasIdeWelcomeIdeLayout.Place(AReport: Boolean): Boolean;
var
  mBackup: string;
begin
  Result := False;
  if not TAtlasIdeWelcomePage.Available then
  begin
    Exit;
  end;
  mBackup := TAtlasWelcomeBackup.BackupFile(AtlasFolder);
  // Nur die erste Sicherung zählt: Sie hält das Layout vor Atlas.
  if not FileExists(mBackup) then
  begin
    try
      // Atomar: Eine halb geschriebene Sicherung verlöre das Layout vor Atlas für immer.
      TAtlasDataFile.Write(mBackup, TAtlasWelcomeBackup.Snapshot(FAccess, WelcomeKey));
    except
      on E: Exception do
      begin
        if Assigned(FMessage) then
        begin
          FMessage(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeBackupFailed, [E.Message]));
        end;
        Exit;
      end;
    end;
  end;
  PlaceBoard;
  TAtlasDataFile.Write(PendingFile, 'atlas');
  Result := True;
  if AReport and Assigned(FMessage) then
  begin
    FMessage(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeApplied));
  end;
end;

function TAtlasIdeWelcomeIdeLayout.Unplace(AReport: Boolean): Boolean;
var
  mBackup, mSnapshot: string;
begin
  Result := False;
  mSnapshot := '';
  mBackup := TAtlasWelcomeBackup.BackupFile(AtlasFolder);
  if FileExists(mBackup) then
  begin
    mSnapshot := ReadText(mBackup);
    Result := TAtlasWelcomeBackup.Restore(FAccess, mSnapshot);
  end;
  if not Result then
  begin
    if AReport and Assigned(FMessage) then
    begin
      FMessage(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeNoBackup));
    end;
    Exit;
  end;
  // Bis die IDE den Stand übernommen hat, gilt die Sicherung als gewünschter Stand (CheckPending).
  TAtlasDataFile.Write(PendingFile, mSnapshot);
  System.SysUtils.DeleteFile(mBackup);
  if AReport and Assigned(FMessage) then
  begin
    FMessage(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeResetDone));
  end;
end;

end.
