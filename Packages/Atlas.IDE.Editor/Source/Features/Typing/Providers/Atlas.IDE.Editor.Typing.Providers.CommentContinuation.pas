/// <summary>Stellt die Rechnungen von „Kommentar beim Enter fortsetzen“ als IAtlasCommentContinuationRules
/// bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.CommentContinuation als IAtlasCommentContinuationRules
/// für den Editorteil bereit (#696); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.CommentContinuation.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.CommentContinuation;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.CommentContinuation;

type
  TAtlasCommentContinuationRules = class(TInterfacedObject, IAtlasCommentContinuationRules)
  public
    /// <inheritdoc/>
    function OnEnter(const AText: string; ALine, ACharacter: Integer; const AOptions: TAtlasCommentOptions;
      out AEdit: TAtlasCommentEdit): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasCommentContinuationRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.CommentContinuation;

{ TAtlasCommentContinuationRules }

class function TAtlasCommentContinuationRules.New: IAtlasCommentContinuationRules;
begin
  Result := TAtlasCommentContinuationRules.Create;
end;

function TAtlasCommentContinuationRules.OnEnter(const AText: string; ALine, ACharacter: Integer;
  const AOptions: TAtlasCommentOptions; out AEdit: TAtlasCommentEdit): Boolean;
begin
  Result := TAtlasCommentContinuation.OnEnter(AText, ALine, ACharacter, AOptions, AEdit);
end;

end.
