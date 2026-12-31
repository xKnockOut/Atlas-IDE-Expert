/// <summary>„Muster erkennen …“ auf der Seite Prüfregeln: Server auswerten lassen und den Dialog zeigen.</summary>
/// <remarks>
/// „Muster erkennen …“ auf der Seite Prüfregeln im Modul Prüfregeln (#2614), nur mit ruleChecks.suppressionPatterns.
/// Der
/// Läufer lässt den Server die Unterdrückungen (lsp-ignore) und die Baseline des aktiven Projekts auswerten
/// (AtlasServer --suppression-patterns), liest die Antwort und reicht sie dem Dialog. Der Server liest nur und schreibt
/// nichts; was im Dialog geschieht (Übernehmen, Kopieren, Melden), löst erst ein Klick aus. Den Aufruf des Servers, die
/// Meldung und den Dialog reicht die Shell des Moduls als TAtlasPatternServices herein.</remarks>
unit Atlas.IDE.Rules.Patterns.Runner;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.Patterns.Contract;

type
  /// <summary>Die Auswertung beim Server holen (dauert, wenn das Projekt groß ist); AAnswer ist der JSON-Text, das
  /// Ergebnis die Fehlermeldung oder ''.</summary>
  TAtlasPatternFetch = reference to function(out AAnswer: string): string;

  /// <summary>Was der Läufer braucht; die Shell des Moduls setzt es.</summary>
  TAtlasPatternServices = record
    Fetch: TAtlasPatternFetch;
    Message: TProc<string>;
    Show: TAtlasPatternShow;
    /// <summary>ruleChecks.suppressionPatterns.</summary>
    Enabled: TFunc<Boolean>;
  end;

  TAtlasIdePatterns = class
  public
    /// <summary>Die Funktion ist eingeschaltet.</summary>
    class function CanRun(const AServices: TAtlasPatternServices): Boolean; static;
    /// <summary>Auswerten und den Dialog zeigen; ohne Gruppen zeigt der Dialog, dass keine gefunden wurden.</summary>
    class procedure Run(const AServices: TAtlasPatternServices); static;
  end;

implementation

uses
  Atlas.IDE.Rules.Patterns.Report,
  Atlas.IDE.Rules.Patterns.Internals.Texts;

{ TAtlasIdePatterns }

class function TAtlasIdePatterns.CanRun(const AServices: TAtlasPatternServices): Boolean;
begin
  Result := Assigned(AServices.Enabled) and AServices.Enabled() and Assigned(AServices.Fetch) and
    Assigned(AServices.Show);
end;

class procedure TAtlasIdePatterns.Run(const AServices: TAtlasPatternServices);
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
