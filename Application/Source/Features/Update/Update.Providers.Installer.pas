/// <summary>Befehl install von AtlasUpdate: Erstinstallation aus dem entpackten Release-Paket im Dialog auf der
/// Konsole.</summary>
/// <remarks>
/// Hosted-Feature Update von AtlasUpdate.exe (#1519), Befehl install: Erstinstallation
/// aus dem entpackten Release-Paket im Dialog auf der Konsole (IUpdateConsole).
/// 1. IDE und Profil wählen (alle installierten Delphi-Versionen, eigene
///    Profile aus bds -r, klassische oder 64-Bit-IDE).
/// 2. Zielordner wählen; vorgeschlagen ist %LOCALAPPDATA%\Programs\Atlas,
///    weil dort keine Adminrechte nötig sind.
/// 3. Hat das Paket keine BPLs für die gewählte IDE (Delphi 12), wird die
///    eigene Version aus dem Quelltext gebaut wie beim Update, nur nach
///    ausdrücklichem Ja (Vorgabe nein; --allow-source yes fragt nicht): Die
///    gebauten Packages sind nicht an den Herausgeber gebunden.
/// 4. Module wählen, dann tauschen wie apply (mit Rückfall).
/// Was schon als Argument kommt (--ide, --platform, --registry-key, --target,
/// --select), wird nicht erfragt.</remarks>
unit Update.Providers.Installer;

interface

uses
  Atlas.Text.UpdateRun,
  Atlas.Common.Updates.Contract,
  Update.Contract;

type
  /// <summary>Führt die Erstinstallation im Dialog über IUpdateConsole.</summary>
  TUpdateInstaller = class(TInterfacedObject, IUpdateInstaller)
  private
    FConsole: IUpdateConsole;
    FNewSystem: TUpdateSystemFactory;
    FSystem: TUpdateSystem;
    FArgs: TUpdateArguments;
    FProgram: string;
    /// <summary>Leere Eingabe ist ja.</summary>
    function Agrees(const APrompt: string): Boolean;
    /// <summary>Ja nur ausdrücklich; leere Eingabe ist nein.</summary>
    function Confirms(const APrompt: string): Boolean;
    /// <summary>IDE aus den Argumenten oder im Dialog; False ohne passende IDE.</summary>
    function ChooseIde: Boolean;
    /// <summary>Zielordner aus den Argumenten oder im Dialog; leere Eingabe nimmt den Vorschlag.</summary>
    function ChooseTarget: string;
    /// <summary>Namen der gewählten Module aus ACandidates.</summary>
    function ChooseModules(const ACandidates: TArray<TUpdateCandidate>): TArray<string>;
    /// <summary>Baut die eigene Version nach Rückfrage aus dem Quelltext; '' ohne Zustimmung oder bei Fehler.</summary>
    function BuildFiles: string;
    /// <summary>Ordner mit dem neuen Aufbau: das entpackte Paket oder, ohne BPLs für die IDE, der gebaute Stand im
    /// Staging-Ordner; '' bei Fehler.</summary>
    function FilesDir: string;
    /// <summary>Tauscht die Dateien aus AFilesDir ein und meldet das Ergebnis.</summary>
    function Swap(const AFilesDir: string; const ACandidates: TArray<TUpdateCandidate>): Integer;
    /// <summary>Fragt, was in den Argumenten fehlt, und installiert.</summary>
    function Install: Integer;
  public
    /// <summary>AArgs: Argumente der Befehlszeile; ANewSystem legt das Update-System an; AProgram: Pfad von
    /// AtlasUpdate.exe im entpackten Paket.</summary>
    constructor Create(const AArgs: TUpdateArguments; const ANewSystem: TUpdateSystemFactory;
      const AConsole: IUpdateConsole; const AProgram: string);
    /// <inheritdoc/>
    function Run: Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Updates,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Product.Version,
  Atlas.Common.Updates.Ides,
  Atlas.Common.Updates.Prepare,
  Atlas.Common.Updates.Apply,
  Atlas.Text.AppData;

type
{$SCOPEDENUMS ON}
  TInstallText = (Welcome, NotUnpacked, NoIde, ChooseIde, Ide32, Ide64, Target, Building, Modules, AllModules,
    Module, CloseIde, NotWritable, Installed, Failed, PressEnter);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TInstallText] of TAtlasText = (
    (De: 'Atlas %s installieren'; En: 'Install Atlas %s'),
    (De: 'Bitte das Release-Paket ganz entpacken und AtlasUpdate.exe aus diesem Ordner starten.';
    En: 'Please unpack the whole release package and run AtlasUpdate.exe from that folder.'),
    (De: 'Keine unterstützte Delphi-Version gefunden (Delphi 12 oder 13).';
    En: 'No supported Delphi version found (Delphi 12 or 13).'),
    (De: 'Nummer der IDE: '; En: 'Number of the IDE: '),
    (De: 'klassische IDE'; En: 'classic IDE'),
    (De: '64-Bit-IDE'; En: '64-bit IDE'),
    (De: 'Zielordner [%s]: '; En: 'Target folder [%s]: '),
    (De: 'Das Paket enthält keine Packages für diese IDE. AtlasUpdate kann sie aus dem Quelltext bauen; die ' +
    'gebauten Packages sind nicht an den Herausgeber gebunden (keine Signatur, nur die Prüfsumme sichert den ' +
    'Quelltext). Aus dem Quelltext bauen? [j/N] ';
    En: 'The package has no packages for this IDE. AtlasUpdate can build them from source; the built packages ' +
    'are not bound to the publisher (no signature, only the checksum protects the source). Build from source? ' +
    '[y/N] '),
    (De: 'Module:'; En: 'Modules:'),
    (De: 'Alle Module installieren? [J/n] '; En: 'Install all modules? [Y/n] '),
    (De: '  %s installieren? [J/n] '; En: '  Install %s? [Y/n] '),
    (De: 'Bitte Delphi schließen und dann die Eingabetaste drücken.'; En: 'Please close Delphi, then press Enter.'),
    (De: 'In %s darf AtlasUpdate nicht schreiben. Bitte einen Ordner im Benutzerprofil wählen.';
    En: 'AtlasUpdate may not write to %s. Please choose a folder in your user profile.'),
    (De: 'Atlas %s ist installiert. Beim nächsten Start lädt Delphi die Packages.';
    En: 'Atlas %s is installed. Delphi loads the packages on its next start.'),
    (De: 'Installation nicht abgeschlossen (%s %s); nichts wurde geändert.';
    En: 'Installation not completed (%s %s); nothing was changed.'),
    (De: 'Eingabetaste schließt das Fenster.'; En: 'Press Enter to close this window.'));

/// <summary>%LOCALAPPDATA%\Atlas\Updates.</summary>
function UpdatesRoot: string;
begin
  Result := IncludeTrailingPathDelimiter(TAppData.Local) + 'Atlas\Updates';
end;

function PlatformCaption(const APlatform: string): string;
begin
  if SameText(APlatform, TUpdateIdes.cWin64) then
  begin
    Result := cTexts[TInstallText.Ide64].Text;
  end
  else
  begin
    Result := cTexts[TInstallText.Ide32].Text;
  end;
end;

{ TUpdateInstaller }

constructor TUpdateInstaller.Create(const AArgs: TUpdateArguments; const ANewSystem: TUpdateSystemFactory;
  const AConsole: IUpdateConsole; const AProgram: string);
begin
  inherited Create;
  FArgs := AArgs;
  FNewSystem := ANewSystem;
  FConsole := AConsole;
  FProgram := AProgram;
end;

function TUpdateInstaller.Agrees(const APrompt: string): Boolean;
var
  mAnswer: string;
begin
  mAnswer := LowerCase(FConsole.Ask(APrompt));
  Result := (mAnswer = '') or (mAnswer = 'j') or (mAnswer = 'y') or (mAnswer = 'ja') or (mAnswer = 'yes');
end;

function TUpdateInstaller.Confirms(const APrompt: string): Boolean;
var
  mAnswer: string;
begin
  mAnswer := LowerCase(FConsole.Ask(APrompt));
  Result := (mAnswer = 'j') or (mAnswer = 'y') or (mAnswer = 'ja') or (mAnswer = 'yes');
end;

function TUpdateInstaller.ChooseIde: Boolean;
var
  mChoices: TArray<TUpdateIdeChoice>;
  mIndex, mNumber: Integer;
begin
  if (FArgs.Ide <> '') and (FArgs.Platform <> '') and (FArgs.RegistryKey <> '') then
  begin
    Exit(True);
  end;
  mChoices := TUpdateIdes.Choices(FSystem.Registry, FSystem.Files);
  if Length(mChoices) = 0 then
  begin
    FConsole.Say(cTexts[TInstallText.NoIde].Text);
    Exit(False);
  end;
  for mIndex := 0 to High(mChoices) do
  begin
    FConsole.Say(Format('  %d) %s, %s', [mIndex + 1, mChoices[mIndex].Caption,
      PlatformCaption(mChoices[mIndex].Platform)]));
  end;
  mNumber := 1;
  if Length(mChoices) > 1 then
  begin
    mNumber := StrToIntDef(FConsole.Ask(cTexts[TInstallText.ChooseIde].Text), 0);
  end;
  Result := (mNumber >= 1) and (mNumber <= Length(mChoices));
  if Result then
  begin
    FArgs.Ide := mChoices[mNumber - 1].CompilerVersion;
    FArgs.Platform := mChoices[mNumber - 1].Platform;
    FArgs.RegistryKey := mChoices[mNumber - 1].Profile.RegistryKey;
  end;
end;

function TUpdateInstaller.ChooseTarget: string;
var
  mDefault: string;
begin
  if FArgs.Target <> '' then
  begin
    Exit(FArgs.Target);
  end;
  mDefault := IncludeTrailingPathDelimiter(TAppData.Local) + 'Programs\Atlas';
  Result := FConsole.Ask(cTexts[TInstallText.Target].Fmt([mDefault]));
  if Result = '' then
  begin
    Result := mDefault;
  end;
end;

function TUpdateInstaller.ChooseModules(const ACandidates: TArray<TUpdateCandidate>): TArray<string>;
var
  mCandidate: TUpdateCandidate;
begin
  Result := nil;
  FConsole.Say(cTexts[TInstallText.Modules].Text);
  for mCandidate in ACandidates do
  begin
    FConsole.Say('  ' + mCandidate.Name);
  end;
  // Alle heißt alle, auch früher abgewählte Module im Zielordner.
  if Agrees(cTexts[TInstallText.AllModules].Text) then
  begin
    for mCandidate in ACandidates do
    begin
      Result := Result + [mCandidate.Name];
    end;
    Exit;
  end;
  for mCandidate in ACandidates do
  begin
    if mCandidate.Required or Agrees(cTexts[TInstallText.Module].Fmt([mCandidate.Name])) then
    begin
      Result := Result + [mCandidate.Name];
    end;
  end;
end;

function TUpdateInstaller.BuildFiles: string;
var
  mArgs: TUpdateArguments;
  mPreparation: TUpdatePreparation;
begin
  Result := '';
  mArgs := FArgs;
  if not mArgs.AllowSource then
  begin
    mArgs.AllowSource := Confirms(cTexts[TInstallText.Building].Text);
  end;
  if not mArgs.AllowSource then
  begin
    Exit;
  end;
  mArgs.Command := 'prepare';
  mArgs.Version := TProductVersion.cVersion;
  if mArgs.ManifestUrl = '' then
  begin
    // Die eigene Version steht nur in der Versionsdatei ihres Kanals.
    mArgs.ManifestUrl := TUpdateChannels.UrlOf(Pos('-', mArgs.Version) > 0);
  end;
  mPreparation := TUpdatePreparation.Create(FSystem, mArgs, FProgram);
  try
    if mPreparation.Run = 0 then
    begin
      Result := TUpdateFolders.FilesDir(FArgs.Staging);
    end;
  finally
    mPreparation.Free;
  end;
end;

function TUpdateInstaller.FilesDir: string;
begin
  Result := ExtractFileDir(FProgram);
  if not FSystem.Files.FileExists(TUpdateLayout.Join(TUpdateLayout.Join(Result, FArgs.Platform),
    TUpdateVersions.cBasePackage + TUpdateIdes.PackageSuffix(FArgs.Ide) + '.bpl')) then
  begin
    Result := BuildFiles;
  end;
end;

function TUpdateInstaller.Swap(const AFilesDir: string; const ACandidates: TArray<TUpdateCandidate>): Integer;
var
  mInput: TUpdateApplyInput;
  mInstallation: TUpdateInstallation;
begin
  mInput := Default(TUpdateApplyInput);
  mInput.FilesDir := AFilesDir;
  mInput.WorkDir := FArgs.Staging;
  mInput.RootDir := UpdatesRoot;
  mInput.Version := TProductVersion.cVersion;
  mInput.Candidates := ACandidates;
  mInstallation := TUpdateInstallation.Create(FSystem, FArgs, mInput);
  try
    Result := mInstallation.Run;
    if Result = 0 then
    begin
      FConsole.Say(cTexts[TInstallText.Installed].Fmt([TProductVersion.cVersion]));
    end
    else
    begin
      FConsole.Say(cTexts[TInstallText.Failed].Fmt([mInstallation.Outcome.Reason,
        mInstallation.Outcome.Detail]));
    end;
  finally
    mInstallation.Free;
  end;
end;

function TUpdateInstaller.Install: Integer;
var
  mFilesDir: string;
  mCandidates: TArray<TUpdateCandidate>;
begin
  if not FSystem.Files.FileExists(TUpdateLayout.Join(ExtractFileDir(FProgram), TUpdateLayout.cServerExe)) then
  begin
    FConsole.Say(cTexts[TInstallText.NotUnpacked].Text);
    Exit(1);
  end;
  if not ChooseIde then
  begin
    Exit(1);
  end;
  FArgs.Target := ChooseTarget;
  if not FSystem.Files.CanWrite(FArgs.Target) then
  begin
    FConsole.Say(cTexts[TInstallText.NotWritable].Fmt([FArgs.Target]));
    Exit(1);
  end;
  mFilesDir := FilesDir;
  if mFilesDir = '' then
  begin
    Exit(1);
  end;
  mCandidates := TUpdateFolders.Candidates(FSystem, FArgs, mFilesDir);
  if Length(FArgs.Select) = 0 then
  begin
    FArgs.Select := ChooseModules(mCandidates);
  end;
  FConsole.Ask(cTexts[TInstallText.CloseIde].Text);
  Result := Swap(mFilesDir, mCandidates);
end;

function TUpdateInstaller.Run: Integer;
begin
  FArgs.Command := 'install';
  FArgs.Staging := TUpdateLayout.Join(UpdatesRoot, 'install');
  FArgs.NewModules := TUpdateNewModules.Install;
  FSystem := FNewSystem(TUpdateLayout.Join(FArgs.Staging, TUpdateLayout.cLogFile));
  FConsole.Say(cTexts[TInstallText.Welcome].Fmt([TProductVersion.cVersion]));
  try
    Result := Install;
  except
    on mError: EUpdateError do
    begin
      FConsole.Say(cTexts[TInstallText.Failed].Fmt([mError.Code, mError.Detail]));
      Result := 1;
    end;
  end;
  FConsole.Ask(cTexts[TInstallText.PressEnter].Text);
end;

initialization
  TAtlasTextTables.Add('Update.Providers.Installer', cTexts);

end.
