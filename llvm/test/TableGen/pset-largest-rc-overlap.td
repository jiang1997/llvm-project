// RUN: llvm-tblgen -gen-register-info -I %p/../../include %s | FileCheck %s
// RUN: llvm-tblgen -gen-register-info -I %p/../../include -DWEIGHT_OVERRIDE %s | FileCheck %s

include "llvm/Target/Target.td"

def TestTargetInstrInfo : InstrInfo;

def TestTarget : Target {
  let InstructionSet = TestTargetInstrInfo;
}

def sub_32 : SubRegIndex<32>;

def R0_32 : Register<"r0_32">;
def R1_32 : Register<"r1_32">;
def R2_32 : Register<"r2_32">;
def R3_32 : Register<"r3_32">;
def R4_32 : Register<"r4_32">;

let SubRegIndices = [sub_32] in {
  def R0_64 : RegisterWithSubRegs<"r0_64", [R0_32]>;
}

// Non-overlapping class covering all 5 register units (WeightLimit = 5,
// RegWeight = 1, NumRegs = 5).
def GPR32 : RegisterClass<"TestTarget", [i32], 32,
                          (add R0_32, R1_32, R2_32, R3_32, R4_32)> {
#ifdef WEIGHT_OVERRIDE
  // A weight override must not influence tie-breaking: this gives GPR32 a
  // RegWeight * NumRegs score of 2 * 5 = 10, while the overlapping class below
  // has a score of 1 * 6 = 6. A score-based tie-break would pick the
  // overlapping class.
  let Weight = 2;
#endif
}

// Overlapping class that contains both R0_32 and its super-register R0_64
// (WeightLimit = 5, RegWeight = 1, NumRegs = 6).
// Even though GPR32_WITH_R0_64 is a superclass of GPR32 (and therefore appears
// earlier in register class order), getLargestRegClassForRegPressureSet must
// prefer GPR32 so RegisterClassInfo::computePSetLimit does not double-count
// reserved overlapping registers.
def GPR32_WITH_R0_64 : RegisterClass<"TestTarget", [i32], 32,
                                     (add GPR32, R0_64)>;

// CHECK-LABEL: getLargestRegClassForRegPressureSet(unsigned Idx) const {
// CHECK-NEXT:    static const uint8_t PSetRegClassTable[] = {
// CHECK-NEXT:      TestTarget::GPR32_WITH_R0_64_with_sub_32RegClassID,  // 0: GPR32_WITH_R0_64_with_sub_32
// CHECK-NEXT:      TestTarget::GPR32RegClassID,  // 1: GPR32_WITH_R0_64
// CHECK-NEXT:    };
// CHECK-NEXT:    return getRegClass(PSetRegClassTable[Idx]);
// CHECK-NEXT:  }
