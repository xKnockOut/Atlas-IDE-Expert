/// <summary>IAtlasHelpProvider: öffnet die Seite einer Hilfe im Browser, lokal oder auf GitHub; nur im
/// Hauptthread.</summary>
/// <remarks>
/// Öffnet die Seite einer Hilfe (#1886, Modul Hilfe) im Browser: Ziel aus Atlas.IDE.Help.Topics.Internals.Links in der
/// Sprache der IDE, Quelle nach help.source. Lokal (Ordner Doku neben dem Plugin) über eine kleine Weiterleitungsseite
/// im Temp-Ordner, weil Windows beim Öffnen einer lokalen Datei den Anker verliert; fehlt die lokale Doku, gilt die
/// Doku auf GitHub zum installierten Versionstag (einmal je Anmeldung eine Meldung). Nur im Hauptthread verwenden.
/// Die Dienste von Base (Quelle der Hilfe, Meldungsansicht) übergibt die Shell beim Erzeugen.</remarks>
unit Atlas.IDE.Help.Topics.Adapters.Pages;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Help;

type
  /// <summary>Dienste von Base für die Seiten: Ist die installierte Doku die Quelle (help.source)? Zeile in der
  /// Meldungsansicht. InstallFolder: Ordner des Plugins mit Pfadtrenner am Ende, neben dem Doku liegt.</summary>
  TAtlasHelpPageServices = record
    LocalSource: TFunc<Boolean>;
    InstallFolder: TFunc<string>;
    Message: TProc<string>;
  end;

  TAtlasHelpPages = class(TInterfacedObject, IAtlasHelpProvider)
  private
    FServices: TAtlasHelpPageServices;
    /// <summary>Die Meldung zur fehlenden lokalen Doku steht schon in der Meldungsansicht.</summary>
    FMissingSaid: Boolean;
    /// <summary>Ordner des Plugins aus FServices; '' ohne.</summary>
    function InstallFolder: string;
  public
    /// <summary>Seiten mit den Diensten AServices von Base.</summary>
    constructor Create(const AServices: TAtlasHelpPageServices);
    /// <inheritdoc/>
    function HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
    /// <inheritdoc/>
    function ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Help.Topics.Internals.Links,
  Atlas.IDE.Help.Topics.Internals.Texts;

procedure Open(const ATarget: string);
begin
  ShellExecute(0, 'open', PChar(ATarget), nil, nil, SW_SHOWNORMAL);
end;

/// <summary>Lokale Seite aus der Doku neben AInstallFolder über die Weiterleitung öffnen; False, wenn Ordner oder Seite
/// fehlen.</summary>
function OpenLocal(const AInstallFolder: string; const ATarget: TAtlasHelpTarget): Boolean;
var
  mFolder, mPage, mRedirect: string;
begin
  mFolder := TAtlasHelpLinks.LocalFolder(AInstallFolder,
    function(AFileName: string): Boolean
    begin
      Result := FileExists(AFileName);
    end);
  mPage := TAtlasHelpLinks.LocalPage(ATarget.Path);
  Result := (mFolder <> '') and (mPage <> '') and FileExists(mFolder + mPage);
  if not Result then
  begin
    Exit;
  end;
  mRedirect := TPath.Combine(TPath.Combine(TPath.GetTempPath, 'Atlas'), 'help.html');
  ForceDirectories(ExtractFilePath(mRedirect));
  TFile.WriteAllText(mRedirect, TAtlasHelpLinks.RedirectHtml(TAtlasHelpLinks.LocalUrl(mFolder, mPage,
    ATarget.Anchor)), TEncoding.UTF8);
  Open(mRedirect);
end;

/// <summary>Ziel zu ATopic in der Sprache der IDE; False ohne Seite.</summary>
function TargetOf(const ATopic: TAtlasHelpTopic; out ATarget: TAtlasHelpTarget): Boolean;
var
  mEnglish: Boolean;
begin
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  case ATopic.Kind of
    TAtlasHelpKind.Rule:
      Result := TAtlasHelpLinks.Rule(ATopic.Id, mEnglish, ATarget);
    TAtlasHelpKind.Setting:
      Result := TAtlasHelpLinks.Setting(ATopic.Id, mEnglish, ATarget);
  else
    Result := TAtlasHelpLinks.Window(ATopic.Id, mEnglish, ATarget);
  end;
end;

{ TAtlasHelpPages }

constructor TAtlasHelpPages.Create(const AServices: TAtlasHelpPageServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasHelpPages.InstallFolder: string;
begin
  Result := '';
  if Assigned(FServices.InstallFolder) then
  begin
    Result := FServices.InstallFolder();
  end;
end;

function TAtlasHelpPages.HasHelp(const ATopic: TAtlasHelpTopic): Boolean;
var
  mTarget: TAtlasHelpTarget;
begin
  Result := TargetOf(ATopic, mTarget);
end;

function TAtlasHelpPages.ShowHelp(const ATopic: TAtlasHelpTopic): Boolean;
var
  mTarget: TAtlasHelpTarget;
begin
  Result := TargetOf(ATopic, mTarget);
  if not Result then
  begin
    Exit;
  end;
  if Assigned(FServices.LocalSource) and FServices.LocalSource() then
  begin
    try
      if OpenLocal(InstallFolder, mTarget) then
      begin
        Exit;
      end;
    except
      on mError: Exception do
      begin
        TAtlasGuard.Log('F1 ' + mTarget.Path + ': ' + mError.Message);
      end;
    end;
    if not FMissingSaid then
    begin
      FMissingSaid := True;
      if Assigned(FServices.Message) then
      begin
        FServices.Message(TAtlasHelpTopicStrings.Fmt(TAtlasHelpTopicTextId.LocalDocsMissing, [InstallFolder]));
      end;
    end;
  end;
  Open(TAtlasHelpLinks.OnlineUrl(mTarget, TAtlasVersion.cVersion));
end;

end.
