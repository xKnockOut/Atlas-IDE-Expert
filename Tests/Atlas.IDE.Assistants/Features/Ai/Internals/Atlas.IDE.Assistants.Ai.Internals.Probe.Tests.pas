/// <summary>Tests zu „Verbindung testen“ und „Modelle abrufen“ mit einem Transport ohne Netz.</summary>
unit Atlas.IDE.Assistants.Ai.Internals.Probe.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.Services,
  Atlas.IDE.Assistants.Ai.TestSupport;

type
  /// <summary>Tests von TAtlasIdeAiProbe.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasIdeAiProbeTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Transport mit fester Antwort.</summary>
    FHttp: TFakeAiHttp;
    /// <summary>Hält FHttp.</summary>
    FHttpRef: IAtlasAiHttp;
    /// <summary>Prüfling.</summary>
    FProbe: IAtlasAiProbe;
    /// <summary>Letztes Ergebnis; '' bis es da ist.</summary>
    FText: string;
    /// <summary>Gefundene Modelle, mit Komma verbunden.</summary>
    FModels: string;
    /// <summary>Werte der Seite: eigener Server mit Modell „qwen“.</summary>
    class function Input: TAtlasAssistantsProbeInput; static;
    /// <summary>Antwort des Servers.</summary>
    procedure Answer(AStatus: Integer; const ABody: string);
    /// <summary>Schickt die Probe und wartet auf ihren Text.</summary>
    function Probe(const AInput: TAtlasAssistantsProbeInput): string;
    /// <summary>Ruft die Modelle ab und wartet auf den Text.</summary>
    function Models(const AInput: TAtlasAssistantsProbeInput): string;
    /// <summary>Lässt den Hauptthread laufen, bis das Ergebnis da ist.</summary>
    procedure Await;
  public
    /// <summary>Deutsch, lange Tipppause, Server antwortet noch nichts.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles zurückstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Probe fragt mit den Werten der Seite und nennt das Modell, das geantwortet hat.</summary>
    [Test]
    procedure ProbeNamesTheAnsweringModel;
    /// <summary>Bei einem Fehler steht der Grund da, dahinter die Meldung des Anbieters.</summary>
    [Test]
    procedure FailedProbeNamesCauseAndDetail;
    /// <summary>Erst eine Antwort nach der Tipppause heißt langsam.</summary>
    [Test]
    procedure SlowAnswerMentionsTheDelay;
    /// <summary>Die Modellliste kommt sortiert mit ihrer Anzahl.</summary>
    [Test]
    procedure ModelsAreListed;
    /// <summary>Ohne Liste bleibt die Auswahl leer und der Text sagt, warum.</summary>
    [Test]
    procedure MissingListSaysWhy;
    /// <summary>Freigeben bricht die laufende Anfrage ab, statt auf ihre Zeitgrenze zu warten.</summary>
    [Test]
    procedure ReleaseCancelsTheRequest;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Assistants.Ai.Internals.Catalog,
  Atlas.IDE.Assistants.Ai.Internals.OpenAiCompatible,
  Atlas.IDE.Assistants.Ai.Internals.Probe;

const
  /// <summary>So lange wartet ein Test auf den Hintergrund.</summary>
  cWaitMs = 20000;

type
  /// <summary>Transport, der bis zum Abbruch keine Antwort gibt.</summary>
  TSilentHttp = class(TInterfacedObject, IAtlasAiHttp)
  private
    FStarted: TEvent;
    FCancelled: TEvent;
  public
    /// <summary>Noch keine Anfrage.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Send(const AMethod, AUrl: string; const AHeaders: TArray<TAtlasAiHeader>; const ABody: string;
      ATimeoutMs: Integer): TAtlasAiHttpReply;
    /// <inheritdoc/>
    procedure Cancel;
    /// <summary>Gesetzt, sobald eine Anfrage läuft.</summary>
    property Started: TEvent read FStarted;
  end;

{ TSilentHttp }

constructor TSilentHttp.Create;
begin
  inherited Create;
  FStarted := TEvent.Create(nil, True, False, '');
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TSilentHttp.Destroy;
begin
  FreeAndNil(FCancelled);
  FreeAndNil(FStarted);
  inherited Destroy;
end;

function TSilentHttp.Send(const AMethod, AUrl: string; const AHeaders: TArray<TAtlasAiHeader>; const ABody: string;
  ATimeoutMs: Integer): TAtlasAiHttpReply;
begin
  Result := Default(TAtlasAiHttpReply);
  Result.Failure := TAtlasAiError.Timeout;
  FStarted.SetEvent;
  if FCancelled.WaitFor(cWaitMs) = wrSignaled then
  begin
    Result.Failure := TAtlasAiError.Cancelled;
  end;
end;

procedure TSilentHttp.Cancel;
begin
  FCancelled.SetEvent;
end;

{ TAtlasIdeAiProbeTests }

procedure TAtlasIdeAiProbeTests.Setup;
var
  mSettings: TAtlasPluginSettings;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  // Ohne Netz antwortet der Anbieter sofort; auch ein langsamer Rechner bleibt darunter.
  mSettings.SuggestionsDelayMs := cWaitMs;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FHttp := TFakeAiHttp.Create;
  FHttpRef := FHttp;
  FProbe := TAtlasIdeAiProbe.Create(FHttpRef, nil);
end;

procedure TAtlasIdeAiProbeTests.TearDown;
begin
  FProbe := nil;
  FHttp := nil;
  FHttpRef := nil;
  FText := '';
  FModels := '';
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

class function TAtlasIdeAiProbeTests.Input: TAtlasAssistantsProbeInput;
begin
  Result := Default(TAtlasAssistantsProbeInput);
  Result.ProviderId := TAtlasOpenAiApi.cId;
  Result.Model := 'qwen';
  Result.Url := 'http://localhost:1234/v1';
  Result.TimeoutMs := 700;
end;

procedure TAtlasIdeAiProbeTests.Answer(AStatus: Integer; const ABody: string);
begin
  FHttp.Reply := Default(TAtlasAiHttpReply);
  FHttp.Reply.Status := AStatus;
  FHttp.Reply.Body := ABody;
end;

procedure TAtlasIdeAiProbeTests.Await;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while (FText = '') and (mWatch.ElapsedMilliseconds < cWaitMs) do
  begin
    CheckSynchronize(5);
  end;
end;

function TAtlasIdeAiProbeTests.Probe(const AInput: TAtlasAssistantsProbeInput): string;
begin
  FText := '';
  FProbe.Probe(AInput,
    procedure(const AText: string)
    begin
      FText := AText;
    end);
  Await;
  Result := FText;
end;

function TAtlasIdeAiProbeTests.Models(const AInput: TAtlasAssistantsProbeInput): string;
begin
  FText := '';
  FModels := '-';
  FProbe.Models(AInput,
    procedure(const AModels: TArray<string>; const AText: string)
    begin
      FModels := string.Join(',', AModels);
      FText := AText;
    end);
  Await;
  Result := FText;
end;

procedure TAtlasIdeAiProbeTests.ProbeNamesTheAnsweringModel;
var
  mText: string;
begin
  Answer(200, '{"model":"qwen-7b","choices":[{"message":{"content":"OK"}}]}');
  mText := Probe(Input);
  Assert.StartsWith('Antwort in ', mText);
  Assert.EndsWith(' s, Modell qwen-7b', mText);
  Assert.AreEqual('http://localhost:1234/v1/chat/completions', FHttp.Url);
  Assert.Contains(FHttp.Body, TAtlasAiProviders.cProbeTask);
  Assert.Contains(FHttp.Body, '"qwen"');
  Assert.AreEqual(TAtlasAiProviders.cProbeTimeoutMs, FHttp.TimeoutMs, 'ein lokales Modell lädt beim ersten Mal');
end;

procedure TAtlasIdeAiProbeTests.FailedProbeNamesCauseAndDetail;
var
  mInput: TAtlasAssistantsProbeInput;
begin
  Answer(401, '{"error":{"message":"invalid key"}}');
  Assert.AreEqual('Keine Antwort: Schlüssel abgelehnt (invalid key)', Probe(Input));
  FHttp.Reply := Default(TAtlasAiHttpReply);
  FHttp.Reply.Failure := TAtlasAiError.Unreachable;
  Assert.AreEqual('Keine Antwort: Anbieter nicht erreichbar', Probe(Input), 'ohne Meldung keine Klammer');
  mInput := Input;
  mInput.ProviderId := TAtlasAiProviders.cNone;
  FHttp.Calls := 0;
  Assert.AreEqual('Erst einen KI-Anbieter wählen', Probe(mInput));
  Assert.AreEqual(0, FHttp.Calls);
end;

procedure TAtlasIdeAiProbeTests.SlowAnswerMentionsTheDelay;
var
  mResult: TAtlasAiProbeResult;
  mSeconds: string;
begin
  mResult := Default(TAtlasAiProbeResult);
  mResult.Answer.Model := 'qwen';
  mResult.Ms := 1500;
  mSeconds := '1' + FormatSettings.DecimalSeparator + '5';
  Assert.AreEqual('Antwort in ' + mSeconds + ' s, Modell qwen', TAtlasIdeAiProbe.ProbeText(mResult, 1500));
  Assert.AreEqual('Antwort in ' + mSeconds + ' s, Modell qwen; langsamer als die Tipppause (1499 ms)',
    TAtlasIdeAiProbe.ProbeText(mResult, 1499));
end;

procedure TAtlasIdeAiProbeTests.ModelsAreListed;
begin
  Answer(200, '{"data":[{"id":"qwen"},{"id":"llama"}]}');
  Assert.AreEqual('2 Modelle gefunden; eins auswählen', Models(Input));
  Assert.AreEqual('llama,qwen', FModels);
  Assert.AreEqual('http://localhost:1234/v1/models', FHttp.Url);
  Assert.AreEqual(700, FHttp.TimeoutMs, 'Zeitlimit der Seite');
end;

procedure TAtlasIdeAiProbeTests.MissingListSaysWhy;
var
  mInput: TAtlasAssistantsProbeInput;
begin
  Answer(200, '{"data":[]}');
  Assert.AreEqual('Keine Modellliste (Antwort nicht lesbar); Namen von Hand eintragen', Models(Input));
  Assert.AreEqual('', FModels);
  Answer(404, '');
  Assert.AreEqual('Keine Modellliste (Modell beim Anbieter unbekannt); Namen von Hand eintragen', Models(Input));
  mInput := Input;
  mInput.ProviderId := 'anthropic';
  FHttp.Calls := 0;
  Assert.AreEqual('Keine Modellliste (Antwort nicht lesbar); Namen von Hand eintragen', Models(mInput));
  Assert.AreEqual(0, FHttp.Calls, 'dieser Anbieter kennt keine Liste');
end;

procedure TAtlasIdeAiProbeTests.ReleaseCancelsTheRequest;
var
  mHttp: TSilentHttp;
  mHttpRef: IAtlasAiHttp;
  mProbe: IAtlasAiProbe;
  mWatch: TStopwatch;
begin
  mHttp := TSilentHttp.Create;
  mHttpRef := mHttp;
  mProbe := TAtlasIdeAiProbe.Create(mHttpRef, nil);
  mProbe.Probe(Input,
    procedure(const AText: string)
    begin
      FText := AText;
    end);
  Assert.IsTrue(mHttp.Started.WaitFor(cWaitMs) = wrSignaled);
  mWatch := TStopwatch.StartNew;
  mProbe := nil;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cWaitMs div 2, 'nicht bis zur Zeitgrenze gewartet');
  Await;
  Assert.AreEqual('Keine Antwort: abgebrochen', FText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeAiProbeTests);

end.
