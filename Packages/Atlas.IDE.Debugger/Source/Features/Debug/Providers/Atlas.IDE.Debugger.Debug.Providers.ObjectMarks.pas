/// <summary>Logik der markierten Objekte für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ObjectMarks;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ObjectMarks;

type
  /// <summary>Setzt IAtlasDebugObjectMarksLogic um.</summary>
  TAtlasDebugObjectMarksLogic = class(TInterfacedObject, IAtlasDebugObjectMarksLogic)
  public
    /// <inheritdoc/>
    function NewMarks: IAtlasObjectMarks;
    /// <inheritdoc/>
    function Suggest(const ATypeName, ANameValue: string): string;
    /// <inheritdoc/>
    function LooksLikeObject(const AValueText: string): Boolean;
    /// <inheritdoc/>
    function Decorate(const AValue, ACaption, AFormat: string): string;
    /// <inheritdoc/>
    function ReadClassName(AAddress: UInt64; APointerSize: Integer; const ARead: TAtlasMemoryReader): string;
    /// <inheritdoc/>
    function PlaceText(const AFileName: string; ALine: Integer): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ObjectMarks;

{ TAtlasDebugObjectMarksLogic }

function TAtlasDebugObjectMarksLogic.NewMarks: IAtlasObjectMarks;
begin
  Result := TAtlasObjectMarks.Create;
end;

function TAtlasDebugObjectMarksLogic.Suggest(const ATypeName, ANameValue: string): string;
begin
  Result := TAtlasObjectMarks.Suggest(ATypeName, ANameValue);
end;

function TAtlasDebugObjectMarksLogic.LooksLikeObject(const AValueText: string): Boolean;
begin
  Result := TAtlasObjectMarks.LooksLikeObject(AValueText);
end;

function TAtlasDebugObjectMarksLogic.Decorate(const AValue, ACaption, AFormat: string): string;
begin
  Result := TAtlasObjectMarks.Decorate(AValue, ACaption, AFormat);
end;

function TAtlasDebugObjectMarksLogic.ReadClassName(AAddress: UInt64; APointerSize: Integer;
  const ARead: TAtlasMemoryReader): string;
begin
  Result := TAtlasObjectMarks.ReadClassName(AAddress, APointerSize, ARead);
end;

function TAtlasDebugObjectMarksLogic.PlaceText(const AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasObjectMarks.PlaceText(AFileName, ALine);
end;

end.
