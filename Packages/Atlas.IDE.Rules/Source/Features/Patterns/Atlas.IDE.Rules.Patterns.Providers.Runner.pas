/// <summary>„Muster erkennen …“ auf der Seite Prüfregeln: Server auswerten lassen und den Dialog zeigen.</summary>
/// <remarks>
/// „Muster erkennen …“ auf der Seite Prüfregeln im Modul Prüfregeln (#2614), nur mit ruleChecks.suppressionPatterns.
/// Der
/// Läufer lässt den Server die Unterdrückungen (lsp-ignore) und die Baseline des aktiven Projekts auswerten
/// (AtlasServer --suppression-patterns), liest die Antwort und reicht sie dem Dialog. Der Server liest nur und schreibt
/// nichts; was im Dialog geschieht (Übernehmen, Kopieren, Melden), löst erst ein Klick aus. Den Aufruf des Servers, die
/// Meldung und den Dialog reicht die Shell des Moduls als TAtlasPatternServices herein.</remarks>
unit Atlas.IDE.Rules.Patterns.Providers.Runner;

interface

uses
  Atlas.IDE.Rules.Patterns.Contract;

type
  TAtlasPatternRunner = class(TInterfacedObject, IAtlasPatternRunner)
  public
    /// <inheritdoc/>
    function CanRun(const AServices: TAtlasPatternServices): Boolean;
    /// <inheritdoc/>
    procedure Run(const AServices: TAtlasPatternServices);
  end;

implementation

uses
  Atlas.IDE.Rules.Patterns.Internals.Report,
  Atlas.IDE.Rules.Patterns.Internals.Texts;

{ TAtlasPatternRunner }

function TAtlasPatternRunner.CanRun(const AServices: TAtlasPatternServices): Boolean;
begin
  Result := Assigned(AServices.Enabled) and AServices.Enabled() and Assigned(AServices.Fetch) and
    Assigned(AServices.Show);
end;

procedure TAtlasPatternRunner.Run(const AServices: TAtlasPatternServices);
var
  mAnswer, mError: string;
  mSession: TAtlasPatternSession;
begin
  if not CanRun(AServices) then
  begin
    Exit;
  end;
  if Assigned(AServices.Message) then
  begin
    AServices.Message(TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.MessageRunning));
  end;
  mError := AServices.Fetch(mAnswer);
  mSession := Default(TAtlasPatternSession);
  if (mError = '') and not TAtlasPatternReport.ParseAnswer(mAnswer, mSession.Found) then
  begin
    mError := TAtlasRulesPatternsStrings.Text(TAtlasRulesPatternsTextId.MessageNoAnswer);
  end;
  if mError <> '' then
  begin
    if Assigned(AServices.Message) then
    begin
      AServices.Message(TAtlasRulesPatternsStrings.Fmt(TAtlasRulesPatternsTextId.MessageFailed, [mError]));
    end;
    Exit;
  end;
  mSession.Text := TAtlasPatternReportText.Create;
  AServices.Show(mSession);
end;

end.
