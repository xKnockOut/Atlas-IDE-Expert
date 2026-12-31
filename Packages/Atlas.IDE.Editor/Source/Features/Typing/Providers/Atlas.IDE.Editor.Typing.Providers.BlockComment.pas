/// <summary>Stellt die Rechnungen von „Blockkommentar umschalten“ als IAtlasBlockCommentRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.BlockComment als IAtlasBlockCommentRules für den
/// Editorteil bereit (#703); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.BlockComment.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.BlockComment;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.Typing.Contract.BlockComment;

type
  TAtlasBlockCommentRules = class(TInterfacedObject, IAtlasBlockCommentRules)
  public
    /// <inheritdoc/>
    function Toggle(const ALines: TArray<string>; const ASelectionStart, ASelectionEnd: TLspTextPosition;
      const AOptions: TAtlasBlockCommentOptions): TAtlasBlockCommentResult;
    /// <inheritdoc/>
    function StyleOf(const AValue: string): TAtlasBlockCommentStyle;
    /// <inheritdoc/>
    function FallbackOf(const AValue: string): TAtlasBlockCommentFallback;
    /// <inheritdoc/>
    function ScopeOf(const AValue: string): TAtlasBlockCommentScope;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasBlockCommentRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.BlockComment;

{ TAtlasBlockCommentRules }

class function TAtlasBlockCommentRules.New: IAtlasBlockCommentRules;
begin
  Result := TAtlasBlockCommentRules.Create;
end;

function TAtlasBlockCommentRules.Toggle(const ALines: TArray<string>; const ASelectionStart,
  ASelectionEnd: TLspTextPosition; const AOptions: TAtlasBlockCommentOptions): TAtlasBlockCommentResult;
begin
  Result := TAtlasBlockComment.Toggle(ALines, ASelectionStart, ASelectionEnd, AOptions);
end;

function TAtlasBlockCommentRules.StyleOf(const AValue: string): TAtlasBlockCommentStyle;
begin
  Result := TAtlasBlockComment.StyleOf(AValue);
end;

function TAtlasBlockCommentRules.FallbackOf(const AValue: string): TAtlasBlockCommentFallback;
begin
  Result := TAtlasBlockComment.FallbackOf(AValue);
end;

function TAtlasBlockCommentRules.ScopeOf(const AValue: string): TAtlasBlockCommentScope;
begin
  Result := TAtlasBlockComment.ScopeOf(AValue);
end;

end.
