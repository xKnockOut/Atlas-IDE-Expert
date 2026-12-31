/// <summary>Logik der Debug-Notiz für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Note;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  /// <summary>Setzt IAtlasDebugNoteLogic um.</summary>
  TAtlasDebugNoteLogic = class(TInterfacedObject, IAtlasDebugNoteLogic)
  public
    /// <inheritdoc/>
    function NoteMarkdown(const AData: TAtlasDebugNoteData; const ATexts: TAtlasDebugNoteTexts): string;
    /// <inheritdoc/>
    function NoteFileName(const AStem: string; ATime: TDateTime): string;
    /// <inheritdoc/>
    function NoteHistoryText(const AExceptions: TAtlasDebugExceptions; AMax: Integer): string;
    /// <inheritdoc/>
    function EmptyNoteData: TAtlasDebugNoteData;
    /// <inheritdoc/>
    function NoteValuesOf(AList: IAtlasEvalList; const ATexts: TAtlasDebugNoteTexts): TAtlasDebugNoteValues;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Note;

{ TAtlasDebugNoteLogic }

function TAtlasDebugNoteLogic.NoteMarkdown(const AData: TAtlasDebugNoteData;
  const ATexts: TAtlasDebugNoteTexts): string;
begin
  Result := TAtlasDebugNote.Markdown(AData, ATexts);
end;

function TAtlasDebugNoteLogic.NoteFileName(const AStem: string; ATime: TDateTime): string;
begin
  Result := TAtlasDebugNote.FileName(AStem, ATime);
end;

function TAtlasDebugNoteLogic.NoteHistoryText(const AExceptions: TAtlasDebugExceptions; AMax: Integer): string;
begin
  Result := TAtlasDebugNote.HistoryText(AExceptions, AMax);
end;

function TAtlasDebugNoteLogic.EmptyNoteData: TAtlasDebugNoteData;
begin
  Result := TAtlasDebugNoteData.Empty;
end;

function TAtlasDebugNoteLogic.NoteValuesOf(AList: IAtlasEvalList;
  const ATexts: TAtlasDebugNoteTexts): TAtlasDebugNoteValues;
begin
  Result := TAtlasDebugNote.ValuesOf(AList, ATexts);
end;

end.
