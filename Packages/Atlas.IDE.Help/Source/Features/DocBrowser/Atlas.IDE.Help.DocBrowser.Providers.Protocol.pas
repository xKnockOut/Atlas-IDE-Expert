/// <summary>IAtlasDocBrowserProtocol über TAtlasDocAnswers und TAtlasDocEditorPlace, von der Shell erzeugt.</summary>
/// <remarks>
/// IAtlasDocBrowserProtocol (#2430) über TAtlasDocAnswers und TAtlasDocEditorPlace: So baut das Fenster
/// „Atlas-Doku“ Parameter, liest Antworten und findet die Seite zur Stelle im Editor, ohne die Logik selbst
/// einzubinden. Erzeugt von der Shell.</remarks>
unit Atlas.IDE.Help.DocBrowser.Providers.Protocol;

interface

uses
  Atlas.IDE.Help.DocBrowser.Contract;

type
  TAtlasDocBrowserProtocol = class(TInterfacedObject, IAtlasDocBrowserProtocol)
  public
    /// <inheritdoc/>
    function TreeParams(const AVisibility, AExpectedProject: string): string;
    /// <inheritdoc/>
    function PageParams(const AAddress: TAtlasDocAddress; const AVisibility: string): string;
    /// <inheritdoc/>
    function SearchParams(const AQuery: string; ALimit: Integer; const AVisibility: string): string;
    /// <inheritdoc/>
    function ParseTree(const AAnswer: string; out ATree: TAtlasDocTreeInfo): Boolean;
    /// <inheritdoc/>
    function Covers(const ATree: TAtlasDocTreeInfo; const AProjectFile: string): Boolean;
    /// <inheritdoc/>
    function ParsePage(const AAnswer: string; out APage: TAtlasDocPage): Boolean;
    /// <inheritdoc/>
    function ParseSearch(const AAnswer: string; out AResult: TAtlasDocSearchResult): Boolean;
    /// <inheritdoc/>
    function ParseServeUrl(const AAnswer: string; out AUrl: string): Boolean;
    /// <inheritdoc/>
    function PageUrl(const ABase: string; const AAddress: TAtlasDocAddress): string;
    /// <inheritdoc/>
    function AddressAt(const ALines: TArray<string>; ALine: Integer; const AFileName: string): TAtlasDocAddress;
  end;

implementation

uses
  Atlas.IDE.Help.DocBrowser.Internals.Answers,
  Atlas.IDE.Help.DocBrowser.Internals.EditorPlace;

{ TAtlasDocBrowserProtocol }

function TAtlasDocBrowserProtocol.TreeParams(const AVisibility, AExpectedProject: string): string;
begin
  Result := TAtlasDocAnswers.TreeParams(AVisibility, AExpectedProject);
end;

function TAtlasDocBrowserProtocol.PageParams(const AAddress: TAtlasDocAddress; const AVisibility: string): string;
begin
  Result := TAtlasDocAnswers.PageParams(AAddress, AVisibility);
end;

function TAtlasDocBrowserProtocol.SearchParams(const AQuery: string; ALimit: Integer;
  const AVisibility: string): string;
begin
  Result := TAtlasDocAnswers.SearchParams(AQuery, ALimit, AVisibility);
end;

function TAtlasDocBrowserProtocol.ParseTree(const AAnswer: string; out ATree: TAtlasDocTreeInfo): Boolean;
begin
  Result := TAtlasDocAnswers.ParseTree(AAnswer, ATree);
end;

function TAtlasDocBrowserProtocol.Covers(const ATree: TAtlasDocTreeInfo; const AProjectFile: string): Boolean;
begin
  Result := TAtlasDocAnswers.Covers(ATree, AProjectFile);
end;

function TAtlasDocBrowserProtocol.ParsePage(const AAnswer: string; out APage: TAtlasDocPage): Boolean;
begin
  Result := TAtlasDocAnswers.ParsePage(AAnswer, APage);
end;

function TAtlasDocBrowserProtocol.ParseSearch(const AAnswer: string; out AResult: TAtlasDocSearchResult): Boolean;
begin
  Result := TAtlasDocAnswers.ParseSearch(AAnswer, AResult);
end;

function TAtlasDocBrowserProtocol.ParseServeUrl(const AAnswer: string; out AUrl: string): Boolean;
begin
  Result := TAtlasDocAnswers.ParseServeUrl(AAnswer, AUrl);
end;

function TAtlasDocBrowserProtocol.PageUrl(const ABase: string; const AAddress: TAtlasDocAddress): string;
begin
  Result := TAtlasDocAnswers.PageUrl(ABase, AAddress);
end;

function TAtlasDocBrowserProtocol.AddressAt(const ALines: TArray<string>; ALine: Integer;
  const AFileName: string): TAtlasDocAddress;
begin
  Result := TAtlasDocEditorPlace.AddressAt(ALines, ALine, AFileName);
end;

end.
