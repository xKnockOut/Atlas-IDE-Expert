/// <summary>Logik der markierten Objekte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der markierten Objekte für das Hosting (#3093): füllt TAtlasDebugObjectMarksLogic mit TAtlasObjectMarks und
/// TAtlasObjectMarks (Root) und legt sie in TAtlasDebugObjectMarksSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ObjectMarks;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks;

/// <summary>Logik der markierten Objekte aus Root.</summary>
function ObjectMarksLogic: TAtlasDebugObjectMarksLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseObjectMarksLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseObjectMarksLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.ObjectMarks;

/// <summary>Tabelle und Etiketten.</summary>
procedure FillMarks(var ALogic: TAtlasDebugObjectMarksLogic);
begin
  ALogic.NewMarks :=
    function: IAtlasObjectMarks
    begin
      Result := TAtlasObjectMarks.Create;
    end;
  ALogic.Suggest :=
    function(const ATypeName, ANameValue: string): string
    begin
      Result := TAtlasObjectMarks.Suggest(ATypeName, ANameValue);
    end;
  ALogic.LooksLikeObject :=
    function(const AValueText: string): Boolean
    begin
      Result := TAtlasObjectMarks.LooksLikeObject(AValueText);
    end;
  ALogic.Decorate :=
    function(const AValue, ACaption, AFormat: string): string
    begin
      Result := TAtlasObjectMarks.Decorate(AValue, ACaption, AFormat);
    end;
  ALogic.PlaceText :=
    function(const AFileName: string; ALine: Integer): string
    begin
      Result := TAtlasObjectMarks.PlaceText(AFileName, ALine);
    end;
end;

/// <summary>Klassenname aus dem Speicher.</summary>
procedure FillMemory(var ALogic: TAtlasDebugObjectMarksLogic);
begin
  ALogic.ReadClassName :=
    function(AAddress: UInt64; APointerSize: Integer; const ARead: TAtlasMemoryReader): string
    begin
      Result := TAtlasObjectMarks.ReadClassName(AAddress, APointerSize, ARead);
    end;
end;

function ObjectMarksLogic: TAtlasDebugObjectMarksLogic;
begin
  Result := Default(TAtlasDebugObjectMarksLogic);
  FillMarks(Result);
  FillMemory(Result);
end;

procedure UseObjectMarksLogic;
begin
  TAtlasDebugObjectMarksSlot.Use(ObjectMarksLogic);
end;

procedure ReleaseObjectMarksLogic;
begin
  TAtlasDebugObjectMarksSlot.Release;
end;

end.
