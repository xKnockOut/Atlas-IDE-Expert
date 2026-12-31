/// <summary>Logik der Debug-Notiz für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs Note für das Hosting (#3093): füllt TAtlasDebugNoteLogic aus Root und legt sie in
/// TAtlasDebugNoteSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Note;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Note;

/// <summary>Logik aus Root.</summary>
function NoteLogic: TAtlasDebugNoteLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseNoteLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseNoteLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.Note;

function NoteLogic: TAtlasDebugNoteLogic;
begin
  Result.NoteMarkdown :=
    function(const AData: TAtlasDebugNoteData; const ATexts: TAtlasDebugNoteTexts): string
    begin
      Result := TAtlasDebugNote.Markdown(AData, ATexts);
    end;
  Result.NoteFileName :=
    function(const AStem: string; ATime: TDateTime): string
    begin
      Result := TAtlasDebugNote.FileName(AStem, ATime);
    end;
  Result.NoteHistoryText :=
    function(const AExceptions: TAtlasDebugExceptions; AMax: Integer): string
    begin
      Result := TAtlasDebugNote.HistoryText(AExceptions, AMax);
    end;
  Result.EmptyNoteData :=
    function: TAtlasDebugNoteData
    begin
      Result := TAtlasDebugNoteData.Empty;
    end;
  Result.NoteValuesOf :=
    function(AList: IAtlasEvalList; const ATexts: TAtlasDebugNoteTexts): TAtlasDebugNoteValues
    begin
      Result := TAtlasDebugNote.ValuesOf(AList, ATexts);
    end;
end;

procedure UseNoteLogic;
begin
  TAtlasDebugNoteSlot.Use(NoteLogic);
end;

procedure ReleaseNoteLogic;
begin
  TAtlasDebugNoteSlot.Release;
end;

end.
