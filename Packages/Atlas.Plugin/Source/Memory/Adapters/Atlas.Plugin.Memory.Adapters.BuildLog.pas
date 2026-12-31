/// <summary>Adressraum der IDE im Protokoll zu Beginn und am Ende jedes Gruppenlaufs.</summary>
/// <remarks>
/// Adressraum der IDE im Protokoll (atlas.log): Zu Beginn und am Ende jedes
/// Gruppenlaufs schreibt Atlas eine Zeile mit belegtem und gesamtem
/// Adressraum sowie dem größten freien Block. Läuft der Adressraum der
/// 32-Bit-IDE beim Bauen voll, meldet dcc keinen Speicherfehler, sondern
/// wechselnde interne Fehler (F2084 AV, GPF, URW), und Atlas selbst scheitert
/// mit EOutOfMemory oder EThread. Die Zeilen zeigen, ob es daran liegt, ohne
/// dass jemand während des Builds messen muss. Sie entstehen im Hauptthread;
/// gemessen wird mit TAtlasAddressSpace.</remarks>
unit Atlas.Plugin.Memory.Adapters.BuildLog;

interface

uses
  Atlas.Plugin.Build.Events;

type
  /// <summary>Schreibt den Adressraum zu Beginn und am Ende jedes Gruppenlaufs ins Protokoll.</summary>
  TAtlasAddressSpaceLog = class(TAtlasCompileParticipant)
  public
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Memory.AddressSpace,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasAddressSpaceLog }

procedure TAtlasAddressSpaceLog.GroupStarted(AKind: TAtlasCompileKind);
var
  mSpace: TAtlasAddressSpace;
begin
  mSpace := TAtlasAddressSpace.Measure;
  TAtlasGuard.Log(Format('Address space before build: used %d of %d MB, largest free block %d MB',
    [mSpace.UsedMb, mSpace.TotalMb, mSpace.LargestFreeMb]));
end;

procedure TAtlasAddressSpaceLog.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
var
  mSpace: TAtlasAddressSpace;
begin
  mSpace := TAtlasAddressSpace.Measure;
  TAtlasGuard.Log(Format('Address space after build: used %d of %d MB, largest free block %d MB',
    [mSpace.UsedMb, mSpace.TotalMb, mSpace.LargestFreeMb]));
end;

end.
