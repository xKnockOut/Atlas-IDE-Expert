/// <summary>Suche nach Bedeutung im Modul Suche: Zusatzquelle der Palette mit den Diensten von Base.</summary>
/// <remarks>
/// Suche nach Bedeutung im Modul Suche (#2294), Teil der Komposition: Die Palette fragt mit „?“ (Zusatzquelle
/// TAtlasMeaningPaletteSource), Enter startet den Ablauf (Atlas.IDE.Search.Meaning.Hosting.Service) mit Server,
/// Ergebnisfenster und Meldungszeile von Base. Befehle laufen über den Scope des Moduls (Regel 3); beim Stopp gibt die
/// Liste ihre Aktionen frei.</remarks>
unit Atlas.IDE.Search.Shell.Meaning;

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
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Search.Meaning.Contract,
  Atlas.IDE.Search.Meaning.Providers.Answer,
  Atlas.IDE.Search.Meaning.Adapters.Palette,
  Atlas.IDE.Search.Meaning.Hosting.Service,
  Atlas.IDE.Search.Meaning.Hosting.Texts,
  Atlas.IDE.Search.Shell.Results,
  Atlas.IDE.Search.Shell.Settings;

/// <summary>Uri der Datei im Editor; '' ohne Editor.</summary>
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

function Services(const AScope: IAtlasModuleScope): TAtlasMeaningServices;
begin
  Result := Default(TAtlasMeaningServices);
  Result.Answers := TAtlasMeaningAnswers.Create;
  Result.Command :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasSearchResults.Command(AScope, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
  Result.Hint := TAtlasSearchResults.Hint;
  Result.Results := TAtlasSearchResults.Window;
  Result.EditorUri := EditorUri;
end;

/// <summary>Stellt die Frage über AScope; eigene Routine, damit die anonyme Methode nur ihre Werte festhält.
/// </summary>
function Asker(const AScope: IAtlasModuleScope): TProc<string>;
begin
  Result :=
    procedure(AQuestion: string)
    begin
      TAtlasMeaningSearch.Ask(Services(AScope), AQuestion);
    end;
end;

function Texts: TAtlasMeaningPaletteTexts;
begin
  Result := Default(TAtlasMeaningPaletteTexts);
  Result.Title := TAtlasMeaningStrings.Text(TAtlasMeaningTextId.Title);
  Result.Status := TAtlasMeaningStrings.Text(TAtlasMeaningTextId.Status);
  Result.Empty := TAtlasMeaningStrings.Text(TAtlasMeaningTextId.Empty);
  Result.Path := TAtlasMeaningStrings.Text(TAtlasMeaningTextId.Path);
end;

{ TAtlasSearchMeaning }

class function TAtlasSearchMeaning.PaletteSource(const AScope: IAtlasModuleScope): IAtlasPaletteSource;
begin
  Result := nil;
  if TAtlasSearchShellSettings.Current.SearchMeaning then
  begin
    Result := TAtlasMeaningPaletteSource.Create(Texts, Asker(AScope));
  end;
end;

class procedure TAtlasSearchMeaning.Release;
begin
  TAtlasSearchResults.Release(cAtlasMeaningOwner);
end;

end.
