unit Atlas.IDE.Editor.Typing.Providers.CommentContinuation;

// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.CommentContinuation als IAtlasCommentContinuationRules für den
// Editorteil bereit (#696); die Composition reicht sie beim Anmelden an
// Atlas.IDE.Editor.Typing.Hosting.CommentContinuation.

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.CommentContinuation;

type
  TAtlasCommentContinuationRules = class(TInterfacedObject, IAtlasCommentContinuationRules)
  public
    function OnEnter(const AText: string; ALine, ACharacter: Integer; const AOptions: TAtlasCommentOptions;
      out AEdit: TAtlasCommentEdit): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasCommentContinuationRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.CommentContinuation;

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
