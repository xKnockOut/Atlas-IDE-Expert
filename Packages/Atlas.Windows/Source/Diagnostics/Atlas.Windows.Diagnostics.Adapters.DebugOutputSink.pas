/// <summary>Log-Senke, die jeden Eintrag über OutputDebugString in Debugger oder DebugView schreibt.</summary>
/// <remarks>
/// Log-Senke für Atlas.Common.Logging: schreibt jeden Eintrag über
/// OutputDebugString, sichtbar im Debugger oder in DebugView.</remarks>
unit Atlas.Windows.Diagnostics.Adapters.DebugOutputSink;

interface

uses
  Atlas.Common.Logging.Contract;

type
  TDebugOutputLogSink = class(TInterfacedObject, ILogSink)
  public
    { ILogSink }
    /// <inheritdoc/>
    procedure Write(const AEntry: TLogEntry);
  end;

implementation

uses
  Atlas.Windows.Diagnostics.DebugOutput,
  Atlas.Common.Logging.EntryText;

{ TDebugOutputLogSink }

procedure TDebugOutputLogSink.Write(const AEntry: TLogEntry);
begin
  TDebugOutput.Write(TLogEntryText.PlainLine(AEntry));
end;

end.
