/// <summary>Bereich „Hilfe und Rückmeldung“: Ziel der Atlas-Doku und welche Knöpfe gerade gehen.</summary>
/// <remarks>
/// Bereich „Hilfe und Rückmeldung“ der Willkommensseite (#766), ohne VCL und
/// Open Tools API:
/// - „Atlas-Doku“: die mit Atlas installierte Doku (Doku\index.html im
///   Installationsordner, erzeugt von Tools/Build-Docs.ps1); ohne Installation
///   die Doku-Seite des Repositorys.
/// - Knöpfe des Bereichs und ob sie gerade gehen (Tastenkürzel nur mit der
///   Übersicht aus #520).</remarks>
unit Atlas.IDE.Welcome.Page.Help;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Views;

type
{$SCOPEDENUMS ON}
  TAtlasHelpButton = Atlas.IDE.Welcome.Page.Contract.Views.TAtlasHelpButton;
{$SCOPEDENUMS OFF}

  TAtlasHelp = class
  public const
    cDocsFolder = 'Doku';
    cDocsIndex = 'index.html';
    /// <summary>Doku-Seite des Repositorys, wenn keine installierte Doku da ist.</summary>
    cDocsUrl = 'https://github.com/xKnockOut/Atlas-IDE-Expert/tree/main/docs';
    /// <summary>„Atlas unterstützen“: Spendenseite (PayPal), fest; nichts wird gesendet.</summary>
    cDonateUrl = 'https://www.paypal.com/paypalme/xKnockOut288';
  public
    /// <summary>Doku\index.html im Ordner APluginDir oder eine Ebene darüber (BPL in Win32\ bzw. Win64\);
    /// '' ohne. AExists prüft eine Datei.</summary>
    class function LocalDocs(const APluginDir: string; const AExists: TFunc<string, Boolean>): string; static;
    /// <summary>Lokale Doku oder DocsUrl.</summary>
    class function DocsTarget(const APluginDir: string; const AExists: TFunc<string, Boolean>): string; static;
    /// <summary>Geht der Knopf AButton? Tastenkürzel nur mit der Übersicht (keys.overview, #520).</summary>
    class function Enabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean; static;
  end;

implementation

{ TAtlasHelp }

class function TAtlasHelp.LocalDocs(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
var
  mFolder, mParent, mCandidate: string;
begin
  Result := '';
  if (APluginDir = '') or not Assigned(AExists) then
  begin
    Exit;
  end;
  mFolder := IncludeTrailingPathDelimiter(APluginDir);
  mCandidate := mFolder + cDocsFolder + PathDelim + cDocsIndex;
  if AExists(mCandidate) then
  begin
    Exit(mCandidate);
  end;
  mParent := ExtractFilePath(ExcludeTrailingPathDelimiter(mFolder));
  if mParent = '' then
  begin
    Exit;
  end;
  mCandidate := IncludeTrailingPathDelimiter(mParent) + cDocsFolder + PathDelim + cDocsIndex;
  if AExists(mCandidate) then
  begin
    Result := mCandidate;
  end;
end;

class function TAtlasHelp.DocsTarget(const APluginDir: string; const AExists: TFunc<string, Boolean>): string;
begin
  Result := LocalDocs(APluginDir, AExists);
  if Result = '' then
  begin
    Result := cDocsUrl;
  end;
end;

class function TAtlasHelp.Enabled(AButton: TAtlasHelpButton; AKeysAvailable: Boolean): Boolean;
begin
  Result := True;
  if AButton = TAtlasHelpButton.Keys then
  begin
    Result := AKeysAvailable;
  end;
end;

end.
