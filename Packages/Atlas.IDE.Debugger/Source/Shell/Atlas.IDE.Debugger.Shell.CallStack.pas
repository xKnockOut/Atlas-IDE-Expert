/// <summary>Modul Debugger, Teil der Komposition: das Fenster „Atlas-Aufrufstapel“ (#843).</summary>
/// <remarks>
/// Liefert den Teil der Feature-Tabelle (debug.callStackWindow; Serverantworten über den Scope des Moduls), den Befehl
/// samt Sichtbarkeit und das Weiterreichen des Themas; Atlas.IDE.Debugger.Shell.Session nimmt sie in die Teile und
/// Befehle der Threads auf.</remarks>
unit Atlas.IDE.Debugger.Shell.CallStack;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Teil und Befehl des Fensters „Atlas-Aufrufstapel“.</summary>
  TAtlasDebugCallStackShell = class
  private
    FObjects: TAtlasDebugObjects;
    /// <summary>Start mit Serverbefehlen im Hintergrund über Base und den Scope AScope; die Antwort kommt nur, solange
    /// das Modul angemeldet ist.</summary>
    function CallStackStarter(const AScope: IAtlasModuleScope): TProc;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>Teil „DebugCallStackWindow“; Serverantworten über AScope.</summary>
    function CallStackParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
    /// <summary>Befehl Atlas.DebugCallStack: Fenster „Atlas-Aufrufstapel“, sichtbar mit
    /// debug.callStackWindow.</summary>
    function CallStackCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Nach einem Wechsel des IDE-Themas.</summary>
    procedure CallStackThemeChanged;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.CommandsTexts,
  Atlas.IDE.Debugger.Shell.Settings,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Adapters.Module;

function CallStackVisible: Boolean;
begin
  Result := TAtlasDebuggerShellSettings.Current.DebugCallStackWindow;
end;

{ TAtlasDebugCallStackShell }

constructor TAtlasDebugCallStackShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

function TAtlasDebugCallStackShell.CallStackCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [TAtlasDebugModule.Command('Atlas.DebugCallStack',
    TAtlasDebugCommandsStrings.Text(TAtlasDebugCommandsTextId.CallStackCommand),
    FObjects.Stops.CallStack.ShowWindow, CallStackVisible)];
end;

procedure TAtlasDebugCallStackShell.CallStackThemeChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FObjects.Stops.CallStack.ThemeChanged);
end;

function TAtlasDebugCallStackShell.CallStackStarter(const AScope: IAtlasModuleScope): TProc;
begin
  Result :=
    procedure
    begin
      FObjects.Stops.CallStack.Start(
        function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
        begin
          Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Debugger, ACommand, AArgumentsJson,
            ATimeoutMs, ADone);
        end,
        procedure(AText: string)
        begin
          TAtlasIdeHost.Message(AText);
        end);
    end;
end;

function TAtlasDebugCallStackShell.CallStackParts(const AScope: IAtlasModuleScope): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Fenster „Atlas-Aufrufstapel“: Zuhörer der Debug-Sitzung, Zeitgeber und Fenster; aus = nichts, der
    // Aufrufstack der IDE bleibt, wie er ist.
    TAtlasFeaturePart.When('DebugCallStackWindow',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and CallStackVisible;
      end,
      function: Boolean
      begin
        Result := FObjects.Stops.CallStack.Started;
      end, CallStackStarter(AScope), FObjects.Stops.CallStack.Release)];
end;

end.
