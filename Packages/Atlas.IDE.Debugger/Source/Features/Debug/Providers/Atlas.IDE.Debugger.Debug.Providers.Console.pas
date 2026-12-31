/// <summary>Logik der Konsole im Fenster für das Hosting, umgesetzt mit den Internals des Features (#581,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Console;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Console;

type
  /// <summary>Setzt IAtlasDebugConsoleLogic um.</summary>
  TAtlasDebugConsoleLogic = class(TInterfacedObject, IAtlasDebugConsoleLogic)
  public
    /// <inheritdoc/>
    function NewBuffer(ACodePage, AMaxLines: Integer): IAtlasConsoleBuffer;
    /// <inheritdoc/>
    function KindOfFile(const AFileName: string): TAtlasImageKind;
    /// <inheritdoc/>
    function Choose(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice;
    /// <inheritdoc/>
    function ExitCodeText(ACode: Cardinal): string;
    /// <inheritdoc/>
    function AttachNext(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep;
    /// <inheritdoc/>
    function ColorFor(AStream: TAtlasConsoleStream; ABackground, ADefault: Cardinal): Cardinal;
    /// <inheritdoc/>
    function FindLocation(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean;
    /// <inheritdoc/>
    function ResolveFile(const AFileName: string; const AFolders: TArray<string>): string;
    /// <inheritdoc/>
    function NewProcess(ACodePage: Integer): IAtlasConsoleProcess;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.ConsoleProcess,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.ConsoleCapture,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleLocations;

{ TAtlasDebugConsoleLogic }

function TAtlasDebugConsoleLogic.NewBuffer(ACodePage, AMaxLines: Integer): IAtlasConsoleBuffer;
begin
  Result := TAtlasConsoleBuffer.Create(ACodePage, AMaxLines);
end;

function TAtlasDebugConsoleLogic.KindOfFile(const AFileName: string): TAtlasImageKind;
begin
  Result := TAtlasConsoleImage.KindOfFile(AFileName);
end;

function TAtlasDebugConsoleLogic.Choose(const AFacts: TAtlasConsoleLaunchFacts): TAtlasConsoleLaunchChoice;
begin
  Result := TAtlasConsoleLaunch.Choose(AFacts);
end;

function TAtlasDebugConsoleLogic.ExitCodeText(ACode: Cardinal): string;
begin
  Result := TAtlasConsoleLaunch.ExitCodeText(ACode);
end;

function TAtlasDebugConsoleLogic.AttachNext(const AFacts: TAtlasConsoleAttachFacts): TAtlasConsoleAttachStep;
begin
  Result := TAtlasConsoleAttach.Next(AFacts);
end;

function TAtlasDebugConsoleLogic.ColorFor(AStream: TAtlasConsoleStream; ABackground, ADefault: Cardinal): Cardinal;
begin
  Result := TAtlasConsoleColors.ForStream(AStream, ABackground, ADefault);
end;

function TAtlasDebugConsoleLogic.FindLocation(const AText: string; out ALocation: TAtlasConsoleLocation): Boolean;
begin
  Result := TAtlasConsoleLocations.Find(AText, ALocation);
end;

function TAtlasDebugConsoleLogic.ResolveFile(const AFileName: string; const AFolders: TArray<string>): string;
begin
  Result := TAtlasConsoleLocations.Resolve(AFileName, AFolders);
end;

function TAtlasDebugConsoleLogic.NewProcess(ACodePage: Integer): IAtlasConsoleProcess;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasConsoleProcess.Create(ACodePage);
{$ELSE}
  Result := nil;
{$ENDIF}
end;

end.
