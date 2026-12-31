/// <summary>Öffnet die Seite einer Hilfe im Browser, lokal oder auf GitHub; nur im Hauptthread.</summary>
/// <remarks>
/// Öffnet die Seite einer Hilfe (#1886, Modul Hilfe) im Browser: Ziel aus Atlas.IDE.Help.Topics.Links in der Sprache
/// der IDE, Quelle nach help.source. Lokal (Ordner Doku neben dem Plugin) über eine kleine Weiterleitungsseite im
/// Temp-Ordner, weil Windows beim Öffnen einer lokalen Datei den Anker verliert; fehlt die lokale Doku, gilt die Doku
/// auf GitHub zum installierten Versionstag (einmal je Sitzung eine Meldung). Nur im Hauptthread verwenden.
/// Die Dienste von Base (Quelle der Hilfe, Meldungsansicht) setzt die Shell über Use.</remarks>
unit Atlas.IDE.Help.Topics.Pages;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Help.Topics.Links;

type
  /// <summary>Dienste von Base für die Seiten: Ist die installierte Doku die Quelle (help.source)? Zeile in der
  /// Meldungsansicht.</summary>
  TAtlasHelpPageServices = record
    LocalSource: TFunc<Boolean>;
    Message: TProc<string>;
  end;

  TAtlasIdeHelpPages = class
  private class var
    FServices: TAtlasHelpPageServices;
  public
    /// <summary>Dienste setzen (Shell beim Anmelden); Default beim Abmelden.</summary>
    class procedure Use(const AServices: TAtlasHelpPageServices); static;
    /// <summary>Ziel zu ATopic in der Sprache der IDE; False ohne Seite.</summary>
    class function TargetOf(const ATopic: TAtlasHelpTopic; out ATarget: TAtlasHelpTarget): Boolean; static;
    /// <summary>Seite zu ATopic öffnen; False ohne Seite.</summary>
    class function Show(const ATopic: TAtlasHelpTopic): Boolean; static;
  end;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  Winapi.ShellAPI,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Help.Topics.Texts;

var
  GMissingSaid: Boolean;

procedure Open(const ATarget: string);
begin
  ShellExecute(0, 'open', PChar(ATarget), nil, nil, SW_SHOWNORMAL);
end;

function PluginDir: string;
begin
  Result := ExtractFilePath(GetModuleName(HInstance));
end;

/// <summary>Lokale Seite über die Weiterleitung öffnen; False, wenn Ordner oder Seite fehlen.</summary>
function OpenLocal(const ATarget: TAtlasHelpTarget): Boolean;
var
  mFolder, mPage, mRedirect: string;
begin
  mFolder := TAtlasHelpLinks.LocalFolder(PluginDir,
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

{ TAtlasIdeHelpPages }

class procedure TAtlasIdeHelpPages.Use(const AServices: TAtlasHelpPageServices);
begin
  FServices := AServices;
end;

class function TAtlasIdeHelpPages.TargetOf(const ATopic: TAtlasHelpTopic; out ATarget: TAtlasHelpTarget): Boolean;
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

class function TAtlasIdeHelpPages.Show(const ATopic: TAtlasHelpTopic): Boolean;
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
      if OpenLocal(mTarget) then
      begin
        Exit;
      end;
    except
      on mError: Exception do
      begin
        TAtlasGuard.Log('F1 ' + mTarget.Path + ': ' + mError.Message);
      end;
    end;
    if not GMissingSaid then
    begin
      GMissingSaid := True;
      if Assigned(FServices.Message) then
      begin
        FServices.Message(TAtlasHelpStrings.Fmt(TAtlasHelpTextId.LocalDocsMissing, [PluginDir]));
      end;
    end;
  end;
  Open(TAtlasHelpLinks.OnlineUrl(mTarget, TAtlasVersion.cVersion));
end;

end.
