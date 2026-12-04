unit Atlas.IDE.Search.Shell.Meaning;

// Suche nach Bedeutung im Modul Suche (#2294), Teil der Komposition: Die Palette fragt mit „?“ (Zusatzquelle
// TAtlasMeaningPaletteSource), Enter schickt die Frage an atlas.server.searchMeaning (startet den Server bei Bedarf),
// die Stellen zeigt das Ergebnisfenster von Base (IAtlasResultsItems), Hinweise ohne Treffer die Meldungszeile. Die
// Antwort erreicht das Modul nur, solange sein Scope offen ist (Regel 3); beim Stopp gibt die Liste ihre Aktionen
// frei.

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasSearchMeaning = class
  public
    /// <summary>Zusatzquelle der Palette, deren Fragen über AScope laufen; nil mit search.meaning aus.</summary>
    class function PaletteSource(const AScope: IAtlasModuleScope): IAtlasPaletteSource; static;
    /// <summary>Liste im Ergebnisfenster vom Modul lösen (Stopp).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.Meaning.Answer,
  Atlas.IDE.Search.Meaning.Adapters.Palette,
  Atlas.IDE.Search.Shell.Texts;

const
  /// <summary>Die erste Frage liest alle Projekt-Units, danach rechnet der Server Millisekunden.</summary>
  cTimeoutMs = 60000;
  cCommand = 'atlas.server.searchMeaning';

function ResultsWindow: IAtlasResultsItems;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasResultsItems, Result) then
  begin
    Result := nil;
  end;
end;

procedure Hint(const AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

/// <summary>Antwort auf AQuestion im Ergebnisfenster bzw. als Hinweis.</summary>
procedure Show(const AQuestion, AJson: string);
var
  mAnswer: TAtlasMeaningAnswer;
  mResults: IAtlasResultsItems;
begin
  mAnswer := TAtlasMeaningAnswer.Parse(AJson);
  mResults := ResultsWindow;
  if not mAnswer.Answered then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningNoServer));
  end
  else if mAnswer.Words = 0 then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningNoWords));
  end
  else if Length(mAnswer.Hits) = 0 then
  begin
    Hint(TAtlasSearchStrings.Fmt(TAtlasSearchTextId.MeaningNoHits, [AQuestion]));
  end
  else if mResults = nil then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningNoResults));
  end
  else
  begin
    mResults.ShowItems(TAtlasMeaningList.ItemsOf(mAnswer,
      TAtlasSearchStrings.Fmt(TAtlasSearchTextId.MeaningListTitle, [AQuestion, Length(mAnswer.Hits)])));
  end;
end;

/// <summary>Uri der Datei im Editor (eigene Synonyme aus ihren Einstellungen); '' ohne Editor.</summary>
function EditorUri: string;
var
  mEditor: IAtlasActiveEditor;
begin
  Result := '';
  mEditor := TAtlasIdeHost.ActiveEditor;
  if (mEditor <> nil) and (mEditor.Caret.FileName <> '') then
  begin
    Result := TLspSession.PathToUri(mEditor.Caret.FileName);
  end;
end;

/// <summary>Stellt die Frage über AScope; eigene Routine, damit die anonyme Methode nur ihre Werte festhält.
/// </summary>
function Asker(const AScope: IAtlasModuleScope): TProc<string>;
begin
  Result :=
    procedure(AQuestion: string)
    var
      mQuestion: string;
    begin
      if TAtlasIdeHost.ActiveSession = nil then
      begin
        Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningNoServer));
        Exit;
      end;
      mQuestion := AQuestion;
      if not TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Search, cCommand,
        TAtlasMeaningList.ArgumentsJson(AQuestion, EditorUri), cTimeoutMs,
        procedure(AJson: string)
        begin
          Show(mQuestion, AJson);
        end) then
      begin
        Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningNoServer));
      end;
    end;
end;

function Texts: TAtlasMeaningPaletteTexts;
begin
  Result := Default(TAtlasMeaningPaletteTexts);
  Result.Title := TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningTitle);
  Result.Status := TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningStatus);
  Result.Empty := TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningEmpty);
  Result.Path := TAtlasSearchStrings.Text(TAtlasSearchTextId.MeaningPath);
end;

{ TAtlasSearchMeaning }

class function TAtlasSearchMeaning.PaletteSource(const AScope: IAtlasModuleScope): IAtlasPaletteSource;
begin
  Result := nil;
  if TAtlasSettings.Current.SearchMeaning then
  begin
    Result := TAtlasMeaningPaletteSource.Create(Texts, Asker(AScope));
  end;
end;

class procedure TAtlasSearchMeaning.Release;
var
  mResults: IAtlasResultsItems;
begin
  mResults := ResultsWindow;
  if mResults <> nil then
  begin
    mResults.ReleaseItems(TAtlasMeaningList.cOwner);
  end;
end;

end.
