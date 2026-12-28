/// <summary>--doc-serve: Doku des Ziels als Webseiten auf einem lokalen Port.</summary>
/// <remarks>
/// Host-Rolle Core: --doc-serve &lt;Pfad&gt; (#2429). Doku des Ziels (Package, Ordner oder Unit wie bei --check) als
/// Webseiten unter http://127.0.0.1:&lt;Port&gt;/ (--doc-port, sonst ein freier Port). Index und Doku-Modell wie bei
/// --doc-coverage; vor jeder Seite gleicht der Server den Index mit den Dateien ab und baut das Modell nach
/// Änderungen neu. Läuft bis Strg+C; die Adresse steht auf stderr.</remarks>
unit Core.Linter.DocServe;

interface

uses
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Server,
  Core.CommandLine,
  Core.Linter.Host,
  Core.Linter.ProjectIndex,
  Core.DocServe.Site;

type
  /// <summary>Laufender Doku-Server: Index, Seiten und HTTP-Server; Freigeben hält ihn an.</summary>
  TLinterDocServer = class
  private
    FProject: TLinterProjectIndex;
    FSite: TDocServeSite;
    FServer: THttpServer;
  public
    /// <summary>Übernimmt AProject; beantwortet Anfragen an AListener.</summary>
    constructor Create(AProject: TLinterProjectIndex; const ATitle: string; ABodyDocs: Boolean;
      const AListener: IHttpListener);
    destructor Destroy; override;
    /// <summary>Port, an dem der Server lauscht.</summary>
    function Port: Integer;
    /// <summary>http://127.0.0.1:Port/</summary>
    function Url: string;
  end;

  TLinterDocServe = class
  public
    /// <summary>Port aus --doc-port: '' oder 0 = frei gewählt, sonst 1 bis 65535; False bei anderem Text.</summary>
    class function TryParsePort(const AText: string; out APort: Integer): Boolean; static;
    /// <summary>Startet den Server; Exit-Code 0 (AServer gesetzt) oder 3 bei Aufruffehlern bzw. belegtem Port.
    /// </summary>
    class function Open(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost;
      out AServer: TLinterDocServer): Integer; static;
    /// <summary>Open und dann warten bis Strg+C; Exit-Code 3 bei Fehlern beim Start.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Output,
  Atlas.Common.DocBrowser.Model,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Atlas.Common.Semantics.Hints.Settings;

{$SCOPEDENUMS ON}

type
  TLinterDocServeText = (Port, Serving, PortBusy);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterDocServeText] of TAtlasText = (
    (De: '--doc-port erwartet einen Port von 0 (frei) bis 65535, nicht "%s"';
    En: '--doc-port expects a port from 0 (free) to 65535, not "%s"'),
    (De: 'Doku unter %s (Strg+C beendet)'; En: 'Documentation at %s (Ctrl+C stops)'),
    (De: 'Port %d an 127.0.0.1 lässt sich nicht öffnen (belegt?)'; En: 'Cannot open port %d on 127.0.0.1 (in use?)'));

function ReadDocText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TLinterFiles.ReadText(AFileName, AText);
end;

/// <summary>Quelle der Seiten: Doku-Modell zum Index von AProject, Abgleich über Refresh.</summary>
function SourceOf(AProject: TLinterProjectIndex; const ATitle: string; ABodyDocs: Boolean): TDocServeSource;
begin
  Result := Default(TDocServeSource);
  Result.Title := ATitle;
  Result.NewBrowser :=
    function: TDocBrowser
    var
      mInput: TDocBrowserInput;
    begin
      mInput := Default(TDocBrowserInput);
      mInput.Index := AProject.Index;
      mInput.Files := AProject.Files;
      mInput.Root := AProject.Root;
      mInput.ReadText := ReadDocText;
      mInput.BodyDocs := ABodyDocs;
      Result := TDocBrowser.Create(mInput);
    end;
  Result.Refresh :=
    function: Boolean
    begin
      Result := AProject.Refresh;
    end;
end;

/// <summary>Fehler des Servers auf stderr; der Browser bekommt nur eine feste Meldung.</summary>
procedure ReportError(AError: Exception);
begin
  TLinterOutput.Error(AError.ClassName + ': ' + AError.Message);
end;

constructor TLinterDocServer.Create(AProject: TLinterProjectIndex; const ATitle: string; ABodyDocs: Boolean;
  const AListener: IHttpListener);
begin
  inherited Create;
  FProject := AProject;
  FSite := TDocServeSite.Create(SourceOf(AProject, ATitle, ABodyDocs));
  FServer := THttpServer.Create(AListener, FSite.Handler(), ReportError);
end;

destructor TLinterDocServer.Destroy;
begin
  // Erst den Thread anhalten, dann Seiten und Index, die er benutzt.
  FServer.Free;
  FSite.Free;
  FProject.Free;
  inherited;
end;

function TLinterDocServer.Port: Integer;
begin
  Result := FServer.Port;
end;

function TLinterDocServer.Url: string;
begin
  Result := 'http://127.0.0.1:' + IntToStr(Port) + '/';
end;

class function TLinterDocServe.TryParsePort(const AText: string; out APort: Integer): Boolean;
begin
  APort := 0;
  if Trim(AText) = '' then
  begin
    Exit(True);
  end;
  Result := TryStrToInt(Trim(AText), APort) and (APort >= 0) and (APort <= 65535);
  if not Result then
  begin
    APort := 0;
  end;
end;

class function TLinterDocServe.Open(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost;
  out AServer: TLinterDocServer): Integer;
var
  mPort: Integer;
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mProject: TLinterProjectIndex;
  mListener: IHttpListener;
begin
  AServer := nil;
  TLinterOutput.Warnings(AOptions);
  if not TryParsePort(AOptions.DocPortText, mPort) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocServeText.Port].Fmt([AOptions.DocPortText]));
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.ResolveOrCurrent(AOptions.DocServeTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mSettings := TLinterSettings.Load(mTarget.ConfigRoot);
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, mSettings.DefaultEncoding);
    // Erst den Port öffnen: Ist er belegt, scheitert der Aufruf, bevor der Index geladen ist.
    try
      mListener := AHost.HttpListener(mPort);
    except
      on EHttpListenError do
      begin
        TLinterOutput.Error(cTexts[TLinterDocServeText.PortBusy].Fmt([mPort]));
        Exit(TFindingsOutput.cExitFailure);
      end;
    end;
    mProject := TLinterProjectIndex.Create(AOptions, mTarget, mSettings, AHost);
    // Der Server übernimmt mProject, auch wenn sein Konstruktor scheitert (Destroy gibt es frei).
    AServer := TLinterDocServer.Create(mProject, mTarget.Title, THintSettings.From(mSettings).XmlDocAtBody, mListener);
    Result := TFindingsOutput.cExitClean;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

class function TLinterDocServe.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mServer: TLinterDocServer;
  mForever: TEvent;
begin
  Result := Open(AOptions, AHost, mServer);
  if Result <> TFindingsOutput.cExitClean then
  begin
    Exit;
  end;
  mForever := TEvent.Create(nil, True, False, '');
  try
    TLinterOutput.Error(cTexts[TLinterDocServeText.Serving].Fmt([mServer.Url]));
    // Strg+C beendet den Prozess; bis dahin beantwortet der Thread des Servers die Anfragen.
    mForever.WaitFor(INFINITE);
  finally
    mForever.Free;
    mServer.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.DocServe', cTexts);

end.
