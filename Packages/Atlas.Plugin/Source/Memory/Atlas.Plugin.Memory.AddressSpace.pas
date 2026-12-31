/// <summary>Adressraum des eigenen Prozesses: belegt, gesamt und größter freier Block.</summary>
/// <remarks>
/// Die 32-Bit-IDE hat höchstens 4 GB Adressraum. Die Messung liest nur
/// (GlobalMemoryStatusEx, VirtualQuery) und dauert wenige Millisekunden; sie
/// geht aus jedem Thread. Ins Protokoll schreibt sie
/// Atlas.Plugin.Memory.Adapters.BuildLog.</remarks>
unit Atlas.Plugin.Memory.AddressSpace;

interface

type
  TAtlasAddressSpace = record
  public
    UsedMb: Int64;
    TotalMb: Int64;
    LargestFreeMb: Int64;
    /// <summary>Adressraum des eigenen Prozesses; alle Werte 0, wenn die Abfrage scheitert.</summary>
    class function Measure: TAtlasAddressSpace; static;
    /// <summary>Wie Measure ohne den größten freien Block (LargestFreeMb = 0): nur Mikrosekunden, aus jedem Thread.
    /// </summary>
    class function Usage: TAtlasAddressSpace; static;
    /// <summary>Größter freier Block in MB: geht durch den ganzen Adressraum, einige Millisekunden.</summary>
    class function LargestFree: Int64; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

const
  cMb = 1024 * 1024;

{ TAtlasAddressSpace }

class function TAtlasAddressSpace.Measure: TAtlasAddressSpace;
begin
  Result := Usage;
  if Result.TotalMb > 0 then
  begin
    Result.LargestFreeMb := LargestFree;
  end;
end;

class function TAtlasAddressSpace.Usage: TAtlasAddressSpace;
var
  mStatus: TMemoryStatusEx;
begin
  Result := Default(TAtlasAddressSpace);
  FillChar(mStatus, SizeOf(mStatus), 0);
  mStatus.dwLength := SizeOf(mStatus);
  if not GlobalMemoryStatusEx(mStatus) then
  begin
    Exit;
  end;
  Result.TotalMb := Int64(mStatus.ullTotalVirtual div cMb);
  Result.UsedMb := Int64((mStatus.ullTotalVirtual - mStatus.ullAvailVirtual) div cMb);
end;

class function TAtlasAddressSpace.LargestFree: Int64;
var
  mSystem: TSystemInfo;
  mInfo: TMemoryBasicInformation;
  mAddress, mEnd: NativeUInt;
  mLargest: NativeUInt;
begin
  GetSystemInfo(mSystem);
  mAddress := NativeUInt(mSystem.lpMinimumApplicationAddress);
  mEnd := NativeUInt(mSystem.lpMaximumApplicationAddress);
  mLargest := 0;
  while (mAddress < mEnd) and (VirtualQuery(Pointer(mAddress), mInfo, SizeOf(mInfo)) = SizeOf(mInfo)) do
  begin
    if (mInfo.State = MEM_FREE) and (mInfo.RegionSize > mLargest) then
    begin
      mLargest := mInfo.RegionSize;
    end;
    if mInfo.RegionSize = 0 then
    begin
      Break;
    end;
    mAddress := NativeUInt(mInfo.BaseAddress) + mInfo.RegionSize;
  end;
  Result := Int64(mLargest div cMb);
end;

end.
