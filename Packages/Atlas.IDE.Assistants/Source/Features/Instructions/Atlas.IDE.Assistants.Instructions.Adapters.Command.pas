/// <summary>Befehl „Anweisungen für KI-Assistenten aktualisieren“ und Abfrage nach dem Speichern einer
/// atlas.json.</summary>
/// <remarks>
/// Anweisungsdateien für KI-Assistenten im Modul KI-Assistenten (#2615): Befehl „Anweisungen für KI-Assistenten
/// aktualisieren“ (Atlas-Menü und Befehlspalette) lässt den Server den Abschnitt aus atlas.json in jede Datei aus
/// assistants.instructions.file schreiben und zeigt danach je Datei den Vergleich alt/neu in der Meldungsansicht.
/// Nach dem Speichern einer atlas.json fragt das Modul den Stand ab und weist auf veraltete Abschnitte hin
/// (assistants.instructionsHint). Serverbefehle und Meldungen über TAtlasInstructionsServices, die die Shell füllt;
/// Antworten nur, solange der Scope des Moduls offen ist (Regel 3).</remarks>
unit Atlas.IDE.Assistants.Instructions.Adapters.Command;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasModuleScopeFunc = reference to function: IAtlasModuleScope;

  /// <summary>Serverbefehl ACommand im Hintergrund (startet den Server bei Bedarf); ADone im Hauptthread, nur solange
  /// AScope offen ist. False = nicht gestartet.</summary>
  TAtlasInstructionsRun = reference to function(const AScope: IAtlasModuleScope; const ACommand,
    AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;

  /// <summary>Dienste der IDE für den Befehl; die Shell füllt sie.</summary>
  TAtlasInstructionsServices = record
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Der Server läuft.</summary>
    SessionRunning: TFunc<Boolean>;
    RunCommand: TAtlasInstructionsRun;
  end;

  TAtlasIdeInstructions = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource, IAtlasFollowsSaves)
  public const
    cCommandId = 'atlas.assistants.updateInstructions';
    cTimeoutMs = 30000;
  private
    FScope: TAtlasModuleScopeFunc;
    FServices: TAtlasInstructionsServices;
    /// <summary>Server fragen bzw. schreiben lassen; AWrite: Abschnitte schreiben und den Vergleich melden, sonst
    /// nur veraltete Abschnitte melden.</summary>
    procedure Run(const AUri: string; AWrite: Boolean);
  public
    /// <summary>AScope liefert den Scope des Moduls (nil nach dem Abmelden); AServices: Dienste der IDE.</summary>
    constructor Create(const AScope: TAtlasModuleScopeFunc; const AServices: TAtlasInstructionsServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris,
  Atlas.IDE.Assistants.Instructions.Internals.Protocol,
  Atlas.IDE.Assistants.Instructions.Internals.Settings,
  Atlas.IDE.Assistants.Instructions.Internals.Texts;

/// <summary>Meldet eine Datei nach dem Schreiben: geschrieben mit Vergleich, aktuell oder Fehler.</summary>
procedure ReportWritten(const AFile: TAtlasInstructionsFile; const ASay: TProc<string>);
var
  mLine: string;
begin
  if AFile.Error <> '' then
  begin
    ASay(TAtlasInstructionsStrings.Fmt(TAtlasInstructionsTextId.InstructionsFailed,
      [AFile.FileName, AFile.Error]));
  end
  else if AFile.Written then
  begin
    ASay(TAtlasInstructionsStrings.Fmt(TAtlasInstructionsTextId.InstructionsWritten, [AFile.FileName]));
    for mLine in TAtlasInstructions.Diff(AFile.OldSection, AFile.NewSection) do
    begin
      ASay('  ' + mLine);
    end;
  end
  else
  begin
    ASay(TAtlasInstructionsStrings.Fmt(TAtlasInstructionsTextId.InstructionsCurrent, [AFile.FileName]));
  end;
end;

/// <summary>Antwort des Servers melden. Eigene Routine, damit die anonyme Methode nur AWrite einfängt.</summary>
function AnswerHandler(AWrite: Boolean; const ASay: TProc<string>): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    var
      mAnswer: TJSONValue;
      mFiles: TArray<TAtlasInstructionsFile>;
      mFile: TAtlasInstructionsFile;
    begin
      mAnswer := nil;
      if AText <> '' then
      begin
        mAnswer := TJSONValue.ParseJSONValue(AText);
      end;
      try
        mFiles := TAtlasInstructions.Parse(mAnswer);
      finally
        mAnswer.Free;
      end;
      if AWrite and (AText = '') then
      begin
        ASay(TAtlasInstructionsStrings.Text(TAtlasInstructionsTextId.InstructionsNoAnswer));
      end
      else if AWrite and (mFiles = nil) then
      begin
        ASay(TAtlasInstructionsStrings.Text(TAtlasInstructionsTextId.InstructionsNoFiles));
      end;
      for mFile in mFiles do
      begin
        if AWrite then
        begin
          ReportWritten(mFile, ASay);
        end
        else if mFile.Outdated then
        begin
          ASay(TAtlasInstructionsStrings.Fmt(TAtlasInstructionsTextId.InstructionsStale,
            [mFile.FileName]));
        end;
      end;
    end;
end;

{ TAtlasIdeInstructions }

constructor TAtlasIdeInstructions.Create(const AScope: TAtlasModuleScopeFunc;
  const AServices: TAtlasInstructionsServices);
begin
  inherited Create;
  FScope := AScope;
  FServices := AServices;
end;

destructor TAtlasIdeInstructions.Destroy;
begin
  FServices := Default(TAtlasInstructionsServices);
  FScope := nil;
  inherited Destroy;
end;

procedure TAtlasIdeInstructions.Run(const AUri: string; AWrite: Boolean);
var
  mScope: IAtlasModuleScope;
begin
  mScope := FScope();
  if mScope = nil then
  begin
    Exit;
  end;
  // Schreiben startet den Server bei Bedarf; der Hinweis nach dem Speichern fragt nur einen laufenden.
  if not AWrite and not FServices.SessionRunning() then
  begin
    Exit;
  end;
  if not FServices.RunCommand(mScope, TAtlasInstructions.cCommand, TAtlasInstructions.Arguments(AUri, AWrite),
    cTimeoutMs, AnswerHandler(AWrite, FServices.Message)) and AWrite then
  begin
    FServices.Message(TAtlasInstructionsStrings.Text(TAtlasInstructionsTextId.InstructionsNoAnswer));
  end;
end;

/// <summary>Aktion des Befehls: schreiben lassen, gesichert über den Wächter. Eigene Routine, damit die anonymen
/// Methoden nur AInstructions einfangen.</summary>
function WriteAction(AInstructions: TAtlasIdeInstructions): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Server,
        procedure
        begin
          AInstructions.Run('', True);
        end);
    end;
end;

function TAtlasIdeInstructions.Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cCommandId;
  mCommand.Caption := TAtlasInstructionsStrings.Text(TAtlasInstructionsTextId.InstructionsCommand);
  mCommand.Run := WriteAction(Self);
  Result := [mCommand];
end;

function TAtlasIdeInstructions.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
begin
  mEntry := Default(TAtlasMenuEntry);
  mEntry.CommandId := cCommandId;
  mEntry.Place := TAtlasMenuPlace.AtlasMenu;
  Result := [mEntry];
end;

procedure TAtlasIdeInstructions.FileSaved(const AFileName: string);
begin
  if TAtlasInstructionsSettings.Current.AssistantsInstructionsHint and TAtlasInstructions.IsConfigFile(AFileName) then
  begin
    Run(TLspUris.FromPath(AFileName), False);
  end;
end;

end.
