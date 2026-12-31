/// <summary>Layout der Willkommensseite der IDE: Atlas oben einsetzen, Sicherung zurückschreiben, Atlas
/// entfernen.</summary>
/// <remarks>
/// Layout der Willkommensseite der IDE (#753, #761, #1114) für die Steuerung
/// (Atlas.IDE.Welcome.Shell.Commands):
/// - Place sichert den Registry-Schlüssel WelcomePage der IDE nach
///   welcomepage-layout-backup.json im Atlas-Ordner (nur, wenn noch keine
///   Sicherung existiert) und setzt „Atlas“ oben über alle Spalten.
///   Unplace schreibt die Sicherung exakt zurück.
/// - Retire nimmt Atlas von der Willkommensseite der IDE: Gibt es die
///   Sicherung, schreibt es sie zurück und löscht sie; sonst nimmt es seine
///   Kennungen aus dem Schlüssel.
/// - Hält die IDE ihr Layout im Speicher und schreibt es beim Beenden zurück,
///   wiederholt CheckPending beim nächsten Start den gewünschten Stand (Marke
///   …-pending: "atlas" oder der Schlüssel als JSON).</remarks>
unit Atlas.IDE.Welcome.Core.IdeLayout;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Foundation.Registry;

type
  /// <summary>Was das Layout der IDE von seiner Umgebung braucht; füllt die Shell.</summary>
  TAtlasIdeLayoutHost = record
    /// <summary>Registry der IDE.</summary>
    Registry: IAtlasRegistryAccess;
    /// <summary>Basisschlüssel der laufenden IDE (z. B. Software\Embarcadero\BDS\37.0).</summary>
    BaseKey: string;
    /// <summary>Ordner für Sicherung und Marke (%LOCALAPPDATA%\Atlas).</summary>
    Folder: string;
    /// <summary>Hat die IDE eine Willkommensseite?</summary>
    Available: TFunc<Boolean>;
    /// <summary>Soll nach den Einstellungen „Atlas“ oben auf der Willkommensseite der IDE stehen?</summary>
    AtlasWanted: TFunc<Boolean>;
    /// <summary>Zeile in die Meldungsansicht; leer = ohne.</summary>
    Message: TAtlasMessageSink;
  end;

  TAtlasIdeWelcomeIdeLayout = class
  private
    FHost: TAtlasIdeLayoutHost;
    /// <summary>Registry-Schlüssel WelcomePage der IDE.</summary>
    function WelcomeKey: string;
    /// <summary>Datei mit dem Stand, der nach dem nächsten Start gelten soll.</summary>
    function PendingFile: string;
    /// <summary>Datei mit dem Layout vor Atlas.</summary>
    function BackupFile: string;
    /// <summary>Steht der Bereich „Atlas“ oben über alle Spalten?</summary>
    function BoardPlaced: Boolean;
    /// <summary>Setzt den Bereich „Atlas“ oben über alle Spalten; ohne Raster ausgehend von der Vorgabe der
    /// IDE.</summary>
    function PlaceBoard: Boolean;
  public
    /// <summary>AHost: Registry, Ordner, Abfragen der Einstellungen und Meldungen.</summary>
    constructor Create(const AHost: TAtlasIdeLayoutHost);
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
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Core.RegistryBackup,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.IDE.Welcome.Foundation.Ids;

const
  /// <summary>Inhalt der Marke, wenn „Atlas“ oben stehen soll.</summary>
  cPendingAtlas = 'atlas';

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

constructor TAtlasIdeWelcomeIdeLayout.Create(const AHost: TAtlasIdeLayoutHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasIdeWelcomeIdeLayout.WelcomeKey: string;
begin
  Result := TAtlasWelcomeBackup.WelcomeKey(FHost.BaseKey);
end;

function TAtlasIdeWelcomeIdeLayout.PendingFile: string;
begin
  Result := TPath.Combine(FHost.Folder, 'welcomepage-layout-pending');
end;

function TAtlasIdeWelcomeIdeLayout.BackupFile: string;
begin
  Result := TAtlasWelcomeBackup.BackupFile(FHost.Folder);
end;

function TAtlasIdeWelcomeIdeLayout.BoardPlaced: Boolean;
var
  mKey: TAtlasRegKey;
  mLayout: TAtlasHostLayout;
begin
  mKey := TAtlasRegistryKeys.Read(FHost.Registry, WelcomeKey);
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
  mKey := TAtlasRegistryKeys.Read(FHost.Registry, WelcomeKey);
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
      TAtlasRegistryKeys.Replace(FHost.Registry, WelcomeKey, mKey);
    end;
  finally
    mKey.Free;
  end;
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
      mDone: Boolean;
    begin
      if not FileExists(PendingFile) then
      begin
        Exit;
      end;
      mWanted := Trim(ReadText(PendingFile));
      if mWanted = cPendingAtlas then
      begin
        mDone := not FHost.AtlasWanted() or BoardPlaced;
        if not mDone then
        begin
          PlaceBoard;
        end;
      end
      else
      begin
        mDone := TAtlasWelcomeBackup.Matches(FHost.Registry, mWanted) or
          not TAtlasWelcomeBackup.Restore(FHost.Registry, mWanted);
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
      mBackup := BackupFile;
      mSaved := '';
      if FileExists(mBackup) then
      begin
        mSaved := ReadText(mBackup);
      end;
      mOutcome := TAtlasWelcomeRetire.Run(FHost.Registry, WelcomeKey, mSaved, TAtlasWelcomeIds.cPluginPrefix,
        mSnapshot);
      // Die Sicherung hat ausgedient, auch wenn sie nicht mehr lesbar war.
      if FileExists(mBackup) then
      begin
        DeleteFile(mBackup);
      end;
      if mOutcome = TAtlasRetireResult.Nothing then
      begin
        Exit;
      end;
      TAtlasDataFile.Write(PendingFile, mSnapshot);
      FHost.Message.Say(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeRetired));
    end);
end;

procedure TAtlasIdeWelcomeIdeLayout.ClearPending;
begin
  DeleteFile(PendingFile);
end;

function TAtlasIdeWelcomeIdeLayout.Place(AReport: Boolean): Boolean;
var
  mBackup: string;
begin
  Result := False;
  if not FHost.Available() then
  begin
    Exit;
  end;
  mBackup := BackupFile;
  // Nur die erste Sicherung zählt: Sie hält das Layout vor Atlas.
  if not FileExists(mBackup) then
  begin
    try
      // Atomar: Eine halb geschriebene Sicherung verlöre das Layout vor Atlas für immer.
      TAtlasDataFile.Write(mBackup, TAtlasWelcomeBackup.Snapshot(FHost.Registry, WelcomeKey));
    except
      on E: Exception do
      begin
        FHost.Message.Say(TAtlasWelcomeHostStrings.Fmt(TAtlasWelcomeHostTextId.WelcomeBackupFailed, [E.Message]));
        Exit;
      end;
    end;
  end;
  PlaceBoard;
  TAtlasDataFile.Write(PendingFile, cPendingAtlas);
  Result := True;
  if AReport then
  begin
    FHost.Message.Say(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeApplied));
  end;
end;

function TAtlasIdeWelcomeIdeLayout.Unplace(AReport: Boolean): Boolean;
var
  mBackup, mSnapshot: string;
begin
  Result := False;
  mSnapshot := '';
  mBackup := BackupFile;
  if FileExists(mBackup) then
  begin
    mSnapshot := ReadText(mBackup);
    Result := TAtlasWelcomeBackup.Restore(FHost.Registry, mSnapshot);
  end;
  if not Result then
  begin
    if AReport then
    begin
      FHost.Message.Say(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeNoBackup));
    end;
    Exit;
  end;
  // Bis die IDE den Stand übernommen hat, gilt die Sicherung als gewünschter Stand (CheckPending).
  TAtlasDataFile.Write(PendingFile, mSnapshot);
  DeleteFile(mBackup);
  if AReport then
  begin
    FHost.Message.Say(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeResetDone));
  end;
end;

end.
