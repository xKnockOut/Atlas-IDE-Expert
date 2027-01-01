/// <summary>Führt die Client-Befehle der Code-Aktionen im Editor aus.</summary>
/// <remarks>
/// atlas.copyText legt Text in die Zwischenablage, atlas.openFile öffnet eine Datei (Testunit, #274/#189),
/// atlas.goToPosition setzt die Schreibmarke (#915), atlas.showSignatureHelp zeigt danach den Parameter-Hint (#1007),
/// atlas.showUnitRelations (#896) und atlas.splitUnit (#2154) öffnen Fenster anderer Module. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.CodeActions.Hosting.ClientCommands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.CodeActions.Contract;

type
  /// <summary>Client-Befehle ohne Umbaudialog.</summary>
  TAtlasIdeClientCommands = record
  public
    /// <summary>ACommand ausführen, wenn es ein Client-Befehl ist; False für alle anderen. ASay: Zeile für die
    /// Meldungsansicht.</summary>
    class function TryRun(const ACommand: TAtlasClientCommand; const AServices: TAtlasCodeActionServices;
      const ASay: TProc<string>): Boolean; static;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.CodeActions.Hosting.Texts;

{ TAtlasIdeClientCommands }

class function TAtlasIdeClientCommands.TryRun(const ACommand: TAtlasClientCommand;
  const AServices: TAtlasCodeActionServices; const ASay: TProc<string>): Boolean;
begin
  Result := ACommand.Kind <> TAtlasClientCommandKind.None;
  if not ACommand.Complete then
  begin
    Exit;
  end;
  case ACommand.Kind of
    TAtlasClientCommandKind.CopyText:
      begin
        Clipboard.AsText := ACommand.Text;
        TAtlasCalls.Send(ASay, TAtlasCodeActionTexts.Text(TAtlasCodeActionTextId.TextCopied));
      end;
    TAtlasClientCommandKind.OpenFile:
      TAtlasIdeNavigation.GoToLocation(ACommand.Text, 0, 0);
    TAtlasClientCommandKind.GoToPosition:
      TAtlasIdeNavigation.GoToPosition(ACommand.Line, ACommand.Character);
    TAtlasClientCommandKind.SignatureHelp:
      begin
        TAtlasIdeNavigation.GoToPosition(ACommand.Line, ACommand.Character);
        TAtlasCalls.Call(AServices.SignatureHelp);
      end;
    TAtlasClientCommandKind.UnitRelations:
      TAtlasCalls.Call(AServices.UnitRelations);
    TAtlasClientCommandKind.SplitUnit:
      TAtlasCalls.Call(AServices.SplitUnit);
    TAtlasClientCommandKind.None:
      Result := False;
  end;
end;

end.
