/// <summary>Suche nach Bedeutung: Frage an den Server, Antwort im Ergebnisfenster oder als Hinweis.</summary>
/// <remarks>
/// Ablauf der Suche nach Bedeutung (#2294): Die Frage aus der Palette geht an atlas.server.searchMeaning, die Stellen
/// zeigt das Ergebnisfenster von Base (IAtlasResultsItems), Hinweise ohne Treffer die Meldungszeile. Server,
/// Ergebnisfenster, Hinweis und Editor reicht die Shell als TAtlasMeaningServices herein; die Antwort erreicht das
/// Modul nur, solange es angemeldet ist (Regel 3).</remarks>
unit Atlas.IDE.Search.Meaning.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.Meaning.Contract;

type
  /// <summary>Befehl an den Server im Hintergrund; startet ihn bei Bedarf. ADone läuft im Hauptthread und nur, solange
  /// das Modul angemeldet ist. False = nicht gestartet.</summary>
  TAtlasMeaningCommand = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Was die Suche nach Bedeutung von Base braucht; die Shell des Moduls setzt es.</summary>
  TAtlasMeaningServices = record
    Answers: IAtlasMeaningAnswers;
    Command: TAtlasMeaningCommand;
    /// <summary>Hinweis an den Benutzer.</summary>
    Hint: TProc<string>;
    /// <summary>Ergebnisfenster; nil, solange Base keins bereitstellt.</summary>
    Results: TFunc<IAtlasResultsItems>;
    /// <summary>Uri der Datei im Editor (eigene Synonyme aus ihren Einstellungen); '' ohne Editor.</summary>
    EditorUri: TFunc<string>;
  end;

  TAtlasMeaningSearch = class
  public const
    cCommand = 'atlas.server.searchMeaning';
    /// <summary>Die erste Frage liest alle Projekt-Units, danach rechnet der Server Millisekunden.</summary>
    cTimeoutMs = 60000;
  public
    /// <summary>Stellt die Frage AQuestion; die Antwort zeigt das Ergebnisfenster bzw. ein Hinweis.</summary>
    class procedure Ask(const AServices: TAtlasMeaningServices; const AQuestion: string); static;
  end;

implementation

uses
  Atlas.IDE.Search.Meaning.Hosting.Texts;

/// <summary>Antwort auf AQuestion im Ergebnisfenster bzw. als Hinweis.</summary>
procedure Show(const AServices: TAtlasMeaningServices; const AQuestion, AJson: string);
var
  mAnswer: TAtlasMeaningAnswer;
  mResults: IAtlasResultsItems;
begin
  mAnswer := AServices.Answers.Parse(AJson);
  mResults := AServices.Results();
  if not mAnswer.Answered then
  begin
    AServices.Hint(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoServer));
  end
  else if mAnswer.Words = 0 then
  begin
    AServices.Hint(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoWords));
  end
  else if Length(mAnswer.Hits) = 0 then
  begin
    AServices.Hint(TAtlasMeaningStrings.Fmt(TAtlasMeaningTextId.NoHits, [AQuestion]));
  end
  else if mResults = nil then
  begin
    AServices.Hint(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoResults));
  end
  else
  begin
    mResults.ShowItems(AServices.Answers.ItemsOf(mAnswer,
      TAtlasMeaningStrings.Fmt(TAtlasMeaningTextId.ListTitle, [AQuestion, Length(mAnswer.Hits)])));
  end;
end;

/// <summary>Rückruf für die Antwort; eigene Routine, damit der Rahmen nur Dienste und Frage hält.</summary>
function Answer(const AServices: TAtlasMeaningServices; const AQuestion: string): TProc<string>;
begin
  Result :=
    procedure(AJson: string)
    begin
      Show(AServices, AQuestion, AJson);
    end;
end;

{ TAtlasMeaningSearch }

class procedure TAtlasMeaningSearch.Ask(const AServices: TAtlasMeaningServices; const AQuestion: string);
begin
  if not AServices.Command(cCommand, AServices.Answers.ArgumentsJson(AQuestion, AServices.EditorUri()), cTimeoutMs,
    Answer(AServices, AQuestion)) then
  begin
    AServices.Hint(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoServer));
  end;
end;

end.
